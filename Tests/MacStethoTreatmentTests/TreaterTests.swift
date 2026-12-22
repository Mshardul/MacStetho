import Foundation
import MacStethoCore
import MacStethoTreatment
import Testing

private let madeUpTime = Date(timeIntervalSince1970: 1_800_000_000)

private func item(_ name: String, bytes: Int64 = 100, method: RemovalMethod = .delete) -> CleanupItem {
    CleanupItem(
        findingID: "dev", name: name, bytes: bytes, risk: .safe, method: method,
        location: CleanupLocation(url: URL(filePath: "/Users/example/Developer/\(name)/node_modules")))
}

private func plan(_ items: [CleanupItem]) -> TreatmentPlan {
    makePlan(choosing: Set(items.map(\.id)), from: items, ignored: [])
}

/// A made-up remover. It removes nothing on disk; it only records what it was asked to remove.
private actor FakeRemover: Removing {
    enum Fate { case removed, alreadyGone, fails }
    struct Failure: Error {}

    private let fates: [String: Fate]
    private(set) var asked: [String] = []
    private var stopper: (name: String, treater: Treater)?

    init(_ fates: [String: Fate] = [:]) { self.fates = fates }

    func stop(_ treater: Treater, whileRemoving name: String) { stopper = (name, treater) }

    func remove(_ location: CleanupLocation, how: RemovalMethod) async throws -> RemovalOutcome {
        let name = location.url.deletingLastPathComponent().lastPathComponent
        asked.append(name)
        if let stopper, stopper.name == name { await stopper.treater.stopAfterCurrent() }
        switch fates[name] ?? .removed {
        case .removed: return .removed
        case .alreadyGone: return .alreadyGone
        case .fails: throw Failure()
        }
    }
}

/// A made-up log kept in memory. It can fail on a chosen append.
private actor FakeLog: ActivityLogging {
    private let failingAppend: Int?
    private var appends = 0
    private(set) var kept: [ActivityEntry] = []

    init(failingAppend: Int? = nil) { self.failingAppend = failingAppend }

    func append(_ entries: [ActivityEntry]) async throws {
        defer { appends += 1 }
        if appends == failingAppend { throw ActivityError.unreadable }
        kept += entries
    }

    func entries() async throws -> [ActivityEntry] { kept }

    func freedBytes(since: Date) async throws -> Int64 {
        kept.filter { $0.result == .removed && $0.method == .delete && $0.at >= since }.reduce(0) { $0 + $1.bytes }
    }
}

private func treater(_ remover: FakeRemover, _ log: FakeLog) -> Treater {
    Treater(remover: remover, log: log, now: { madeUpTime })
}

private func outcome(_ stream: AsyncThrowingStream<TreatmentProgress, Error>) async throws -> TreatmentResult {
    var result: TreatmentResult?
    for try await step in stream {
        if case .finished(let done) = step { result = done }
    }
    return try #require(result)
}

@Test func refusesWhenIgnoreListUnreadable() async throws {
    let remover = FakeRemover()
    let log = FakeLog()
    let run = await treater(remover, log).run(plan([item("a")]), ignoreListReadable: false)
    await #expect(throws: Refusal.ignoreListUnreadable) { _ = try await outcome(run) }
    #expect(await remover.asked.isEmpty)
    #expect(await log.kept.isEmpty)
}

@Test func refusesWhenRecordNotWritable() async throws {
    let remover = FakeRemover()
    let run = await treater(remover, FakeLog(failingAppend: 0)).run(plan([item("a")]), ignoreListReadable: true)
    await #expect(throws: Refusal.recordNotWritable) { _ = try await outcome(run) }
    #expect(await remover.asked.isEmpty)
}

@Test func oneFailureStopsNothingElse() async throws {
    let items = [item("a"), item("b"), item("c")]
    let remover = FakeRemover(["b": .fails])
    let log = FakeLog()
    let result = try await outcome(await treater(remover, log).run(plan(items), ignoreListReadable: true))
    #expect(await remover.asked == ["a", "b", "c"])
    #expect(result.removed == [items[0].id, items[2].id])
    #expect(result.failed == [items[1].id])
    #expect(result.freedBytes == 200)
    let kept = await log.kept
    #expect(kept.map(\.result) == [.started, .removed, .failed, .removed])
    #expect(kept[0].bytes == 0)
    #expect(zip(kept, kept.dropFirst()).allSatisfy { $0.at < $1.at })
}

@Test func alreadyGoneIsNotAFailure() async throws {
    let items = [item("a"), item("b")]
    let log = FakeLog()
    let run = await treater(FakeRemover(["a": .alreadyGone]), log).run(plan(items), ignoreListReadable: true)
    let result = try await outcome(run)
    #expect(result.alreadyGone == [items[0].id])
    #expect(result.failed.isEmpty)
    #expect(result.freedBytes == 100)
    #expect(await log.kept.map(\.result) == [.started, .alreadyGone, .removed])
}

@Test func stopAfterCurrentKeepsDoneWork() async throws {
    let items = [item("a"), item("b"), item("c")]
    let remover = FakeRemover()
    let log = FakeLog()
    let treater = treater(remover, log)
    await remover.stop(treater, whileRemoving: "b")
    let result = try await outcome(await treater.run(plan(items), ignoreListReadable: true))
    #expect(result.stoppedEarly)
    #expect(result.removed == [items[0].id, items[1].id])
    #expect(await remover.asked == ["a", "b"])
    #expect(await log.kept.map(\.name) == ["a", "a", "b"])
}

@Test func recordFailingMidRunStopsFurtherRemovals() async throws {
    let items = [item("a"), item("b"), item("c")]
    let remover = FakeRemover()
    let log = FakeLog(failingAppend: 2)
    let result = try await outcome(await treater(remover, log).run(plan(items), ignoreListReadable: true))
    #expect(result.recordStopped)
    #expect(await remover.asked == ["a", "b"])
    #expect(result.removed == [items[0].id, items[1].id])
    #expect(result.unrecorded == items[1].id)
    #expect(result.freedBytes == 200)
    let kept = await log.kept
    #expect(kept.map(\.result) == [.started, .removed])
    #expect(kept.map(\.name) == ["a", "a"])
}

@Test func freedBytesCountOnlyRemoved() async throws {
    let items = [
        item("a", bytes: 300), item("b", bytes: 500), item("c", bytes: 700, method: .trash), item("d", bytes: 200),
    ]
    let chosen = plan(items)
    let remover = FakeRemover(["a": .alreadyGone, "b": .fails])
    let result = try await outcome(await treater(remover, FakeLog()).run(chosen, ignoreListReadable: true))
    #expect(result.freedBytes == 200)
    #expect(result.movedToTrashBytes == 700)
    #expect(result.unrecorded == nil)
    #expect(result.freedBytes + result.movedToTrashBytes <= chosen.totalBytes)
}

/// A made-up remover that holds each removal until it is let go, so a run stays in progress.
private actor HeldRemover: Removing {
    private var held: CheckedContinuation<Void, Never>?
    private(set) var asked = 0

    var isHolding: Bool { held != nil }

    func remove(_ location: CleanupLocation, how: RemovalMethod) async throws -> RemovalOutcome {
        asked += 1
        await withCheckedContinuation { held = $0 }
        return .removed
    }

    func letGo() {
        held?.resume()
        held = nil
    }
}

@Test func secondRunWhileRunningIsRefused() async throws {
    let items = [item("a"), item("b")]
    let remover = HeldRemover()
    let log = FakeLog()
    let treater = Treater(remover: remover, log: log, now: { madeUpTime })
    let first = Task { try await outcome(await treater.run(plan(items), ignoreListReadable: true)) }
    while !(await remover.isHolding) { await Task.yield() }
    await treater.stopAfterCurrent()
    let second = await treater.run(plan([item("c")]), ignoreListReadable: true)
    await #expect(throws: Refusal.alreadyRunning) { _ = try await outcome(second) }
    #expect(await remover.asked == 1)
    await remover.letGo()
    let result = try await first.value
    #expect(result.stoppedEarly)
    #expect(result.removed == [items[0].id])
    #expect(await log.kept.count == 2)
    let third = Task { try await outcome(await treater.run(plan([item("d")]), ignoreListReadable: true)) }
    while !(await remover.isHolding) { await Task.yield() }
    await remover.letGo()
    #expect(try await third.value.removed.count == 1)
}
