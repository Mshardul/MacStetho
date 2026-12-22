import Darwin
import Foundation
import MacStethoCore
import Synchronization

/// Reads per-process traffic with `/usr/bin/nettop`. Lookups are off.
///
/// The author never runs this while building. Tests must not call it. One run at a time. A run that
/// passes the timeout is stopped and counted as could not read. Names from `nettop` are ignored.
public final class SystemAppTrafficReader: AppTrafficReading, Sendable {
    /// Seconds to wait before stopping `nettop`. The default matches `NetworkLimits`.
    public static let defaultTimeoutSeconds = 8

    private let timeout: Mutex<Int>
    private let gate = Mutex<Bool>(false)

    /// A reader that waits `timeoutSeconds` for `nettop`. Values outside 3...20 use the default.
    public init(timeoutSeconds: Int = defaultTimeoutSeconds) {
        timeout = Mutex(Self.valid(timeoutSeconds))
    }

    /// Changes how long the next run waits, when the settings are read again. Values outside 3...20 use the default.
    public func use(timeoutSeconds: Int) {
        timeout.withLock { $0 = Self.valid(timeoutSeconds) }
    }

    private static func valid(_ seconds: Int) -> Int {
        (3...20).contains(seconds) ? seconds : defaultTimeoutSeconds
    }

    /// One sample of every process `nettop` lists. Throws `ReadError`.
    public func sample() async throws -> [AppTrafficSample] {
        try await acquire()
        defer { release() }
        let output = try await NettopRun(timeoutSeconds: timeout.withLock { $0 }).output()
        let parsed = NettopParser.parse(output)
        if !output.isEmpty, !parsed.recognisedHeader { throw ReadError.unavailable }
        return parsed.samples
    }

    /// Waits until no other run is in flight, then claims the gate.
    private func acquire() async throws {
        while true {
            try Task.checkCancellation()
            let claimed = gate.withLock { busy -> Bool in
                if busy { return false }
                busy = true
                return true
            }
            if claimed { return }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private func release() {
        gate.withLock { $0 = false }
    }
}

/// One `/usr/bin/nettop` launch. Lookups stay off. A timed-out run is stopped.
private struct NettopRun {
    let timeoutSeconds: Int
    /// How long to wait after `SIGTERM` before `SIGKILL`.
    private static let stopBound = Duration.milliseconds(200)

    func output() async throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/nettop")
        process.arguments = ["-P", "-L", "1", "-J", "bytes_in,bytes_out", "-n"]
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw ReadError.unavailable
        }
        return try await finish(process, stdout: stdout)
    }

    /// Waits for the run, stopping it when the timeout or cancellation arrives.
    private func finish(_ process: Process, stdout: Pipe) async throws -> Data {
        let handle = stdout.fileHandleForReading
        let reader = Task.detached { handle.readDataToEndOfFile() }
        let deadline = ContinuousClock.now + .seconds(timeoutSeconds)
        do {
            try await wait(process, until: deadline)
        } catch is CancellationError {
            await stop(process, stdout: stdout, reader: reader)
            throw CancellationError()
        } catch {
            await stop(process, stdout: stdout, reader: reader)
            throw error
        }
        let data = await reader.value
        guard process.terminationStatus == 0 else { throw ReadError.unavailable }
        return data
    }

    /// Polls until the process exits, the timeout arrives, or the task is cancelled.
    private func wait(_ process: Process, until deadline: ContinuousClock.Instant) async throws {
        while process.isRunning {
            try Task.checkCancellation()
            if ContinuousClock.now >= deadline { throw ReadError.unavailable }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    /// `SIGTERM`, then a short wait, then `SIGKILL`. Closes stdout so the reader cannot hang.
    private func stop(_ process: Process, stdout: Pipe, reader: Task<Data, Never>) async {
        process.terminate()
        if await !exited(process, within: Self.stopBound) {
            kill(process.processIdentifier, SIGKILL)
            _ = await exited(process, within: Self.stopBound)
        }
        try? stdout.fileHandleForReading.close()
        _ = await reader.value
    }

    /// Whether the process left within `bound`.
    private func exited(_ process: Process, within bound: Duration) async -> Bool {
        let deadline = ContinuousClock.now + bound
        while process.isRunning {
            if ContinuousClock.now >= deadline { return false }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return true
    }
}
