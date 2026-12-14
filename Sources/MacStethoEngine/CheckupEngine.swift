import MacStethoCore

/// Runs the checks together and keeps the results of the last full run.
public actor CheckupEngine {
    private typealias Ended = (position: Int, result: CheckResult)

    private let checks: [any Check]
    private var running: AsyncStream<Ended>.Continuation?
    /// Goes up on each stop, so a stopped run can tell it is no longer the current one.
    private var stops = 0

    /// The results of the last run that finished.
    public private(set) var latest: CheckupResults?

    /// An engine for `checks`, leaving out those whose id is in `disabled`.
    public init(checks: [any Check], disabled: Set<String> = []) {
        self.checks = checks.filter { !disabled.contains($0.id) }
    }

    /// Runs a checkup. Returns nothing if it is stopped or cancelled, or one is already running.
    public func run(
        onResult: @escaping @Sendable (CheckResult) -> Void = { _ in }
    ) async -> CheckupResults? {
        guard running == nil else { return nil }
        let (stream, continuation) = AsyncStream<Ended>.makeStream()
        running = continuation
        let started = stops
        // Not a task group: that would wait for a stuck check before stopping.
        let tasks = checks.enumerated().map { position, check in
            Task { _ = continuation.yield((position, await check.run())) }
        }
        defer {
            for task in tasks { task.cancel() }
            // After a stop, a newer run may own `running`.
            if stops == started { running = nil }
        }
        return await collect(stream, started: started, onResult: onResult)
    }

    /// Stops the running checkup and discards it. A new one can start at once.
    public func stop() {
        stops += 1
        running?.finish()
        running = nil
    }

    private func collect(
        _ stream: AsyncStream<Ended>, started: Int, onResult: @Sendable (CheckResult) -> Void
    ) async -> CheckupResults? {
        var ended: [Ended] = []
        if !checks.isEmpty {
            for await next in stream {
                if stops != started { break }
                ended.append(next)
                onResult(next.result)
                if ended.count == checks.count { break }
            }
        }
        guard stops == started, !Task.isCancelled, ended.count == checks.count else { return nil }
        let results = CheckupResults(results: ended.sorted { $0.position < $1.position }.map(\.result))
        latest = results
        return results
    }
}
