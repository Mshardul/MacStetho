import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private let gigabyte: Int64 = 1_000_000_000
private let photo = "com.example.photo.updater"

private final class Counts: @unchecked Sendable {
    var delivered: [Problem] = []
    var processorSeconds = 0.0
    var reads = 0
}

private struct FakeSampler: LightSampling {
    func sample() async -> LightSample {
        LightSample(
            takenAt: start, wholeMacPercent: 5, memoryUsedBytes: 8 * gigabyte, memoryTotalBytes: 16 * gigabyte,
            swapUsedBytes: gigabyte, pressureLevel: 0, diskFreeBytes: 200 * gigabyte, diskTotalBytes: 500 * gigabyte)
    }
}

private struct FakeProcesses: ProcessSampling {
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples {
        ProcessSamples(samples: [[], [], []], coreCount: 8, takenAt: start)
    }
}

private struct FakeDelivery: AlertDelivering {
    let counts: Counts
    func deliver(_ problem: Problem) async { counts.delivered.append(problem) }
}

private struct FakeCost: OwnCostReader {
    let counts: Counts
    func read() -> OwnCost { OwnCost(residentBytes: 30_000_000, processorSeconds: counts.processorSeconds) }
}

private actor FakeStartup: StartupReading {
    var items: [StartupItem]
    var fails = false
    let counts: Counts

    init(items: [StartupItem], counts: Counts) {
        self.items = items
        self.counts = counts
    }

    func set(_ items: [StartupItem]) { self.items = items }

    func fail(_ fails: Bool) { self.fails = fails }

    func items() async throws -> StartupSnapshot {
        counts.reads += 1
        if fails { throw ReadError.unavailable }
        return StartupSnapshot(items: items, unreadable: 0, takenAt: start)
    }
}

private func item(
    _ id: String, name: String, switchedOn: Bool, owner: OwnerApp = .none, source: StartupSource = .user
) -> StartupItem {
    StartupItem(
        id: id, name: name, owner: owner, source: source, isOn: switchedOn, programExists: true,
        executableName: name)
}

private func makeCollector(
    counts: Counts, startup: FakeStartup, seen: InMemoryStartupSeenStore,
    enabled: Set<Problem.Kind> = [.diskFull, .stuckApp, .newStartup]
) -> Collector {
    let judge = ProblemJudge(limits: .default, diskLevel: { _ in nil }, stuck: { _ in [] })
    return Collector(
        sampler: FakeSampler(), processes: FakeProcesses(), store: InMemoryHistoryStore(),
        deliverer: FakeDelivery(counts: counts), ownCost: FakeCost(counts: counts), judge: judge, settings: .default,
        muted: { [:] }, enabled: { enabled }, startup: startup, seen: seen)
}

private func tick(_ collector: Collector, at now: Date, context: CollectorContext = CollectorContext()) async {
    _ = await collector.tick(at: now, context: context)
}

private let baselineItems = [
    item("com.example.one", name: "one", switchedOn: true),
    item("com.example.two", name: "two", switchedOn: true),
    item("com.example.off", name: "off", switchedOn: false),
]

@Test func firstSuccessfulReadIsASilentBaseline() async throws {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore()
    await tick(makeCollector(counts: counts, startup: startup, seen: seen), at: start)
    #expect(counts.delivered.isEmpty)
    let saved = try await seen.load()
    #expect(saved?.baselineTaken == true)
    #expect(saved?.labelsOn == ["com.example.one", "com.example.two"])
}

@Test func aLaterItemThatIsOnAlertsOnce() async throws {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore()
    let collector = makeCollector(counts: counts, startup: startup, seen: seen)
    await tick(collector, at: start)
    await startup.set(
        baselineItems + [
            item(photo, name: "updater", switchedOn: true, owner: .app(name: "Photo tool", isRunning: false))
        ])
    await tick(collector, at: start.addingTimeInterval(15 * 60))
    #expect(counts.delivered.count == 1)
    #expect(counts.delivered.first?.id == "startup.new.com.example.photo.updater")
    #expect(counts.delivered.first?.subject == "updater")
    #expect(counts.delivered.first?.ownerName == "Photo tool")
    await tick(collector, at: start.addingTimeInterval(30 * 60))
    #expect(counts.delivered.count == 1)
}

@Test func anItemFirstSeenOffThenOnAlertsOnce() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore()
    let collector = makeCollector(counts: counts, startup: startup, seen: seen)
    await tick(collector, at: start)
    await startup.set([
        item("com.example.one", name: "one", switchedOn: true),
        item("com.example.two", name: "two", switchedOn: true),
        item("com.example.off", name: "off", switchedOn: true),
    ])
    await tick(collector, at: start.addingTimeInterval(15 * 60))
    #expect(counts.delivered.count == 1)
    #expect(counts.delivered.first?.id == "startup.new.com.example.off")
}

@Test func anItemSeenOnThenGoneThenBackDoesNotAlert() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore()
    let collector = makeCollector(counts: counts, startup: startup, seen: seen)
    await tick(collector, at: start)
    await startup.set([
        item("com.example.two", name: "two", switchedOn: true),
        item("com.example.off", name: "off", switchedOn: false),
    ])
    await tick(collector, at: start.addingTimeInterval(15 * 60))
    await startup.set(baselineItems)
    await tick(collector, at: start.addingTimeInterval(30 * 60))
    #expect(counts.delivered.isEmpty)
}

@Test func twoNewItemsGiveTwoNotifications() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore()
    let collector = makeCollector(counts: counts, startup: startup, seen: seen)
    await tick(collector, at: start)
    await startup.set(
        baselineItems + [
            item("com.example.helper.a", name: "helper", switchedOn: true),
            item("com.example.helper.b", name: "helper", switchedOn: true),
        ])
    await tick(collector, at: start.addingTimeInterval(15 * 60))
    #expect(counts.delivered.map(\.id) == ["startup.new.com.example.helper.a", "startup.new.com.example.helper.b"])
}

@Test func theTypeSwitchedOffRecordsWithoutNotifying() async throws {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore()
    let enabled = Enabled()
    let judge = ProblemJudge(limits: .default, diskLevel: { _ in nil }, stuck: { _ in [] })
    let collector = Collector(
        sampler: FakeSampler(), processes: FakeProcesses(), store: InMemoryHistoryStore(),
        deliverer: FakeDelivery(counts: counts), ownCost: FakeCost(counts: counts), judge: judge, settings: .default,
        muted: { [:] }, enabled: { enabled.kinds }, startup: startup, seen: seen)
    await tick(collector, at: start)
    await startup.set(baselineItems + [item(photo, name: "updater", switchedOn: true)])
    await tick(collector, at: start.addingTimeInterval(15 * 60))
    #expect(counts.delivered.isEmpty)
    #expect(try await seen.load()?.labelsOn.contains(photo) == true)
    enabled.kinds.insert(.newStartup)
    await tick(collector, at: start.addingTimeInterval(30 * 60))
    #expect(counts.delivered.isEmpty)
}

private final class Enabled: @unchecked Sendable {
    var kinds: Set<Problem.Kind> = [.diskFull, .stuckApp]
}

@Test func anUnreadableSeenListNotifiesNothingAndIsNotOverwritten() async throws {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore(StartupSeen(baselineTaken: true, labelsOn: ["com.example.one"]))
    await seen.setFailLoad(true)
    await tick(makeCollector(counts: counts, startup: startup, seen: seen), at: start)
    #expect(counts.delivered.isEmpty)
    await seen.setFailLoad(false)
    #expect(try await seen.load()?.labelsOn == ["com.example.one"])
}

@Test func aFailedFolderReadNotifiesNothing() async throws {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let seen = InMemoryStartupSeenStore(StartupSeen(baselineTaken: true, labelsOn: ["com.example.one"]))
    await startup.fail(true)
    await tick(makeCollector(counts: counts, startup: startup, seen: seen), at: start)
    #expect(counts.delivered.isEmpty)
    #expect(try await seen.load()?.labelsOn == ["com.example.one"])
}

@Test func monitoringOffReadsNothing() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    await tick(
        makeCollector(counts: counts, startup: startup, seen: InMemoryStartupSeenStore()), at: start,
        context: CollectorContext(recording: false))
    #expect(counts.reads == 0)
}

@Test func anHourReadsStartupAtMostFiveTimesAfterTheFirst() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let collector = makeCollector(counts: counts, startup: startup, seen: InMemoryStartupSeenStore())
    var now = start
    while now.timeIntervalSince(start) <= 60 * 60 {
        let state = await collector.tick(at: now, context: CollectorContext())
        guard let wait = state.nextInterval else { break }
        now = now.addingTimeInterval(Double(wait.components.seconds))
    }
    #expect(counts.reads <= 6)
}

@Test func aLabelWithDotsRoundTrips() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let collector = makeCollector(counts: counts, startup: startup, seen: InMemoryStartupSeenStore())
    await tick(collector, at: start)
    await startup.set(baselineItems + [item(photo, name: "updater", switchedOn: true)])
    await tick(collector, at: start.addingTimeInterval(15 * 60))
    #expect(counts.delivered.first?.id == Problem.newStartupPrefix + photo)
}

@Test func asleepReadsNoStartupList() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    await tick(
        makeCollector(counts: counts, startup: startup, seen: InMemoryStartupSeenStore()), at: start,
        context: CollectorContext(asleep: true))
    #expect(counts.reads == 0)
}

@Test func theGovernorSkipsTheStartupRead() async {
    let counts = Counts()
    let startup = FakeStartup(items: baselineItems, counts: counts)
    let collector = makeCollector(counts: counts, startup: startup, seen: InMemoryStartupSeenStore())
    var now = start
    for _ in 0..<10 {
        counts.processorSeconds += 60 * 0.05
        _ = await collector.tick(at: now, context: CollectorContext())
        now = now.addingTimeInterval(60)
    }
    let reads = counts.reads
    #expect(reads > 0)
    for _ in 0..<10 {
        counts.processorSeconds += 60 * 0.05
        _ = await collector.tick(at: now, context: CollectorContext())
        now = now.addingTimeInterval(60)
    }
    #expect(counts.reads == reads)
}
