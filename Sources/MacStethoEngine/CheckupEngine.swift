import MacStethoCore

/// Runs the checks together and keeps the results of the last full run.
public actor CheckupEngine {
    private typealias Ended = (position: Int, result: CheckResult)

    private var checks: [any Check]
    private var running: AsyncStream<Ended>.Continuation?
    /// Goes up on each stop, so a stopped run can tell it is no longer the current one.
    private var stops = 0

    /// The results of the last run that finished.
    public private(set) var latest: CheckupResults?
    /// Ids of checks started and not yet ended, including any that a stopped run left behind.
    public private(set) var stillRunning: Set<String> = []

    /// An engine for `checks`, leaving out those whose id is in `disabled`.
    public init(checks: [any Check], disabled: Set<String> = []) {
        self.checks = checks.filter { !disabled.contains($0.id) }
    }

    /// Runs a checkup. Returns nothing if it is stopped or cancelled, or one is already running.
    public func run(
        onResult: @escaping @Sendable (CheckResult) -> Void = { _ in }
    ) async -> CheckupResults? {
        guard running == nil, !Task.isCancelled else { return nil }
        let (stream, continuation) = AsyncStream<Ended>.makeStream()
        running = continuation
        let started = stops
        // Not a task group: that would wait for a stuck check before stopping.
        let tasks = checks.enumerated().compactMap { position, check in
            start(check, at: position, into: continuation)
        }
        let count = checks.count
        defer {
            for task in tasks { task.cancel() }
            // After a stop, a newer run may own `running`.
            if stops == started { running = nil }
        }
        return await collect(stream, count: count, started: started, onResult: onResult)
    }

    /// Replaces the checks from the next run on. A check still running is remembered.
    public func replace(checks: [any Check], disabled: Set<String> = []) {
        self.checks = checks.filter { !disabled.contains($0.id) }
    }

    /// Starts one check, or reports it at once if an earlier run of it has not ended.
    private func start(
        _ check: any Check, at position: Int, into continuation: AsyncStream<Ended>.Continuation
    ) -> Task<Void, Never>? {
        guard stillRunning.insert(check.id).inserted else {
            let result = CheckResult(checkID: check.id, area: check.area, outcome: .couldNotCheck(.unavailable))
            continuation.yield((position, result))
            return nil
        }
        return Task {
            let result = await check.run()
            // Before the yield, so a finished run never leaves an id behind.
            stillRunning.remove(check.id)
            continuation.yield((position, result))
        }
    }

    /// Stops the running checkup and discards it. A new one can start at once.
    public func stop() {
        stops += 1
        running?.finish()
        running = nil
    }

    private func collect(
        _ stream: AsyncStream<Ended>, count: Int, started: Int, onResult: @Sendable (CheckResult) -> Void
    ) async -> CheckupResults? {
        var ended: [Ended] = []
        if count > 0 {
            for await next in stream {
                if stops != started { break }
                ended.append(next)
                onResult(next.result)
                if ended.count == count { break }
            }
        }
        guard stops == started, !Task.isCancelled, ended.count == count else { return nil }
        let results = CheckupResults(results: ended.sorted { $0.position < $1.position }.map(\.result))
        latest = results
        return results
    }
}
