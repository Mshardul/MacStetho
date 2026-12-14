import Dispatch
import MacStethoCore
import MacStethoEngine
import Testing

/// Holds a check until opened, and ignores cancellation.
private actor Gate {
    private var isOpen = false
    private var isEntered = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var watching: [CheckedContinuation<Void, Never>] = []
    private let holdsOnlyFirst: Bool
    private(set) var passes = 0

    init(holdsOnlyFirst: Bool = false) {
        self.holdsOnlyFirst = holdsOnlyFirst
    }

    func pass() async {
        passes += 1
        let isHeld = !isOpen && !(holdsOnlyFirst && isEntered)
        isEntered = true
        for continuation in watching { continuation.resume() }
        watching = []
        if isHeld { await withCheckedContinuation { waiting.append($0) } }
    }

    func entered() async {
        if !isEntered { await withCheckedContinuation { watching.append($0) } }
    }

    func open() {
        isOpen = true
        for continuation in waiting { continuation.resume() }
        waiting = []
    }

    func close() {
        isOpen = false
        isEntered = false
    }
}

private struct FakeCheck: Check {
    let id: String
    var gate: Gate?
    var fails = false
    let area = Area.disk
    let name: StaticString = "fake"

    func collect() async throws -> Int {
        await gate?.pass()
        if fails { throw ReadError.unavailable }
        return 0
    }

    func judge(_ facts: Int) -> [Finding] { [] }
}

@Test func aFailingCheckDoesNotAffectTheOthers() async throws {
    let engine = CheckupEngine(checks: [FakeCheck(id: "a", fails: true), FakeCheck(id: "b")])
    let results = try #require(await engine.run())
    #expect(results.results.map(\.checkID) == ["a", "b"])
    #expect(results.results.map(\.outcome) == [.couldNotCheck(.unavailable), .checked([])])
    #expect(await engine.latest == results)
}

@Test func progressIsReportedForEachCheck() async {
    let (ended, report) = AsyncStream<String>.makeStream()
    let engine = CheckupEngine(checks: [FakeCheck(id: "a"), FakeCheck(id: "b")])
    _ = await engine.run { report.yield($0.checkID) }
    report.finish()
    var ids: [String] = []
    for await id in ended { ids.append(id) }
    #expect(ids.sorted() == ["a", "b"])
}

@Test func disabledChecksDoNotRun() async throws {
    let engine = CheckupEngine(checks: [FakeCheck(id: "a"), FakeCheck(id: "b")], disabled: ["a"])
    let results = try #require(await engine.run())
    #expect(results.results.map(\.checkID) == ["b"])
}

@Test func noChecksGiveEmptyResults() async {
    #expect(await CheckupEngine(checks: []).run() == CheckupResults(results: []))
}

@Test func stopKeepsThePreviousResultsAndDoesNotWaitForAStuckCheck() async {
    let gate = Gate()
    await gate.open()
    let engine = CheckupEngine(checks: [FakeCheck(id: "a", gate: gate)])
    let previous = await engine.run()

    await gate.close()
    let running = Task { await engine.run() }
    await gate.entered()
    await engine.stop()
    #expect(await running.value == nil)
    #expect(await engine.latest == previous)
    await gate.open()
}

extension CheckupEngine {
    /// Stop then Run with nothing in between, so the stopped run has not ended yet.
    fileprivate func stopAndRunAgain() async -> CheckupResults? {
        stop()
        return await run()
    }
}

@Test func runRightAfterStopStartsANewCheckup() async {
    let gate = Gate(holdsOnlyFirst: true)
    let engine = CheckupEngine(checks: [FakeCheck(id: "a", gate: gate)])
    let stopped = Task { await engine.run() }
    await gate.entered()
    let again = await engine.stopAndRunAgain()
    #expect(again?.results.count == 1)
    #expect(await stopped.value == nil)
    #expect(await engine.latest == again)
    await gate.open()
}

/// Holds its thread, as a check would that does slow work without awaiting.
private struct BlockingCheck: Check {
    let started: AsyncStream<Void>.Continuation
    let release = DispatchSemaphore(value: 0)
    let id = "blocking"
    let area = Area.disk
    let name: StaticString = "blocking"

    func collect() async throws -> Int { 0 }

    func judge(_ facts: Int) -> [Finding] {
        started.yield()
        release.wait()
        return []
    }
}

@Test(.timeLimit(.minutes(1)))
func aCheckThatHoldsItsThreadDoesNotDelayStop() async {
    let (started, report) = AsyncStream<Void>.makeStream()
    let check = BlockingCheck(started: report)
    let engine = CheckupEngine(checks: [check])
    let running = Task { await engine.run() }
    for await _ in started { break }
    await engine.stop()
    #expect(await running.value == nil)
    check.release.signal()
}

@Test func nothingIsReportedAfterStop() async {
    let gate = Gate()
    let engine = CheckupEngine(checks: [FakeCheck(id: "quick"), FakeCheck(id: "held", gate: gate)])
    let (reports, report) = AsyncStream<String>.makeStream()
    let running = Task { await engine.run { report.yield($0.checkID) } }
    var iterator = reports.makeAsyncIterator()
    #expect(await iterator.next() == "quick")
    await engine.stop()
    await gate.open()
    #expect(await running.value == nil)
    report.finish()
    #expect(await iterator.next() == nil)
}

@Test func cancellingTheCallerEndsTheRun() async {
    let gate = Gate()
    let engine = CheckupEngine(checks: [FakeCheck(id: "a", gate: gate)])
    let running = Task { await engine.run() }
    await gate.entered()
    running.cancel()
    #expect(await running.value == nil)
    #expect(await engine.latest == nil)
    await gate.open()
}

@Test func aCancelledRunStartsNoChecks() async {
    let gate = Gate()
    let engine = CheckupEngine(checks: [FakeCheck(id: "a", gate: gate)])
    let task = Task { () -> CheckupResults? in
        withUnsafeCurrentTask { $0?.cancel() }
        return await engine.run()
    }
    #expect(await task.value == nil)
    #expect(await engine.stillRunning.isEmpty)
    await gate.open()
}

@Test(.timeLimit(.minutes(1))) func aStuckCheckIsNotStartedAgainUntilItEnds() async throws {
    let gate = Gate()
    let engine = CheckupEngine(checks: [FakeCheck(id: "a", gate: gate), FakeCheck(id: "b")])
    let (ends, ended) = AsyncStream<String>.makeStream()
    let first = Task { await engine.run { ended.yield($0.checkID) } }
    await gate.entered()
    for await id in ends where id == "b" { break }
    await engine.stop()
    _ = await first.value

    let second = try #require(await engine.run())
    #expect(second.results.map(\.outcome) == [.couldNotCheck(.unavailable), .checked([])])
    #expect(await gate.passes == 1)

    await gate.open()
    var outcome = second.results[0].outcome
    for _ in 0..<1000 where outcome != .checked([]) {
        await Task.yield()
        outcome = try #require(await engine.run()).results[0].outcome
    }
    #expect(outcome == .checked([]))
}

@Test func replacedChecksRunNextTime() async throws {
    let engine = CheckupEngine(checks: [FakeCheck(id: "a")])
    await engine.replace(checks: [FakeCheck(id: "b"), FakeCheck(id: "c")], disabled: ["c"])
    #expect(try #require(await engine.run()).results.map(\.checkID) == ["b"])
}

@Test func aSecondRunWhileRunningReturnsNothing() async {
    let gate = Gate()
    let engine = CheckupEngine(checks: [FakeCheck(id: "a", gate: gate)])
    let first = Task { await engine.run() }
    await gate.entered()
    #expect(await engine.run() == nil)
    await gate.open()
    #expect(await first.value?.results.count == 1)
}
