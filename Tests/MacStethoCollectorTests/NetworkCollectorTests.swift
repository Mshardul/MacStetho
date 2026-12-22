import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import NetworkCheck
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private let megabyte: UInt64 = 1_000_000
private let photoTool = OwnerApp.app(name: "Photo tool", isRunning: false)
private let openPhoto = OwnerApp.app(name: "Photo tool", isRunning: true)

/// Numbers the made-up parts count. Used by one test at a time, on one task.
private final class Counts: @unchecked Sendable {
    var samples = 0
    var reads = 0
    var nettop = 0
    var processorSeconds = 0.0
    var received: UInt64 = 10_000_000
    var sent: UInt64 = 4_000_000
    var helperReceived: UInt64 = 0
    var owner = photoTool
    var helperRunning = true
}

private struct FakeSampler: LightSampling {
    let counts: Counts
    func sample() async -> LightSample {
        counts.samples += 1
        counts.received += 2_400_000
        counts.sent += 800_000
        return LightSample(
            takenAt: start, wholeMacPercent: 5, networkReceivedBytes: counts.received,
            networkSentBytes: counts.sent)
    }
}

private struct FakeProcesses: ProcessSampling {
    let counts: Counts
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples {
        counts.reads += 1
        return ProcessSamples(samples: Array(repeating: [], count: 3), coreCount: 8, takenAt: start)
    }
}

private struct FakeApps: AppTrafficReading {
    let counts: Counts
    func sample() async throws -> [AppTrafficSample] {
        counts.nettop += 1
        counts.helperReceived += 20 * megabyte
        return [AppTrafficSample(pid: 21, receivedBytes: counts.helperReceived, sentBytes: 0)]
    }
}

private struct FakeInventory: ProcessInventory {
    let counts: Counts
    func inventory(limit: Int, gap: Duration) async throws -> ProcessInventorySnapshot {
        let processes: [InventoryProcess] =
            counts.helperRunning
            ? [
                InventoryProcess(
                    id: 21, name: "Photo tool helper", owner: counts.owner, isSystem: false, starter: .unknown,
                    startedAt: start.addingTimeInterval(-3_600), processorPercent: 0, memoryBytes: 1_000_000,
                    listeningPorts: [])
            ] : []
        return ProcessInventorySnapshot(processes: processes, totalFound: processes.count, takenAt: start)
    }
}

private struct FakeDelivery: AlertDelivering {
    func deliver(_ problem: Problem) async {}
}

private struct FakeCost: OwnCostReader {
    let counts: Counts
    func read() -> OwnCost { OwnCost(residentBytes: 30_000_000, processorSeconds: counts.processorSeconds) }
}

private func makeLedger() -> NetworkLedger {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
    return NetworkLedger(DayLedger(processReadInterval: .seconds(300), calendar: calendar))
}

private func makeCollector(
    _ counts: Counts, store: InMemoryHistoryStore, ledger: NetworkLedger = makeLedger()
) -> Collector {
    let judge = ProblemJudge(limits: .default, diskLevel: { _ in nil }, stuck: { _ in [] })
    return Collector(
        sampler: FakeSampler(counts: counts), processes: FakeProcesses(counts: counts), store: store,
        deliverer: FakeDelivery(), ownCost: FakeCost(counts: counts), judge: judge, settings: .default,
        muted: { [:] }, enabled: { [] },
        network: NetworkCollectorParts(
            apps: FakeApps(counts: counts), inventory: FakeInventory(counts: counts), ledger: ledger))
}

/// Runs the collector as the app's timer would, for this many minutes, waiting what each tick asks.
@discardableResult
private func run(_ collector: Collector, minutes: Double, context: CollectorContext) async -> CollectorState {
    var now = start
    var state = CollectorState()
    while now.timeIntervalSince(start) <= minutes * 60 {
        state = await collector.tick(at: now, context: context)
        guard let wait = state.nextInterval else { break }
        now = now.addingTimeInterval(Double(wait.components.seconds))
    }
    return state
}

@Test func aCheckupStoresWholeMacNetworkNumbers() throws {
    let result = CheckResult(
        checkID: "network", area: .network, outcome: .checked([]),
        readings: [
            Metric(name: "receivedTodayBytes", value: 4_100_000_000, unit: .bytes),
            Metric(name: "sentTodayBytes", value: 800_000_000, unit: .bytes),
            Metric(name: "receiveRate", value: 2_400_000, unit: .bytes),
            Metric(name: "sendRate", value: 800_000, unit: .bytes),
        ])
    let point = try #require(
        HistoryRecorder.point(from: CheckupResults(results: [result]), takenAt: start, processesPerPoint: 8))
    #expect(point.value(check: "network", name: "receivedTodayBytes") == 4_100_000_000)
    #expect(point.value(check: "network", name: "sentTodayBytes") == 800_000_000)
    #expect(point.value(check: "network", name: "receiveRate") == 2_400_000)
    #expect(point.value(check: "network", name: "sendRate") == 800_000)
}

@Test func aCollectorPointIncludesTheLiveRate() throws {
    let light = LightSample(
        takenAt: start, wholeMacPercent: 12, networkReceivedBytes: 12_400_000, networkSentBytes: 4_800_000,
        networkReceiveRate: 2_400_000, networkSendRate: 800_000)
    let today = WholeMacToday(receivedBytes: 4_100_000_000, sentBytes: 800_000_000)
    let point = try #require(
        BackgroundPoint.make(
            light: light, processes: nil, takenAt: start, processesPerPoint: 8, networkToday: today))
    #expect(point.value(check: "network", name: "receiveRate") == 2_400_000)
    #expect(point.value(check: "network", name: "sendRate") == 800_000)
    #expect(point.value(check: "network", name: "receivedTodayBytes") == 4_100_000_000)
    #expect(point.value(check: "network", name: "sentTodayBytes") == 800_000_000)
}

@Test func aMissingNetworkReadingIsAGapNotZero() throws {
    let light = LightSample(takenAt: start, wholeMacPercent: 12)
    let point = try #require(
        BackgroundPoint.make(light: light, processes: nil, takenAt: start, processesPerPoint: 8))
    #expect(point.value(check: "network", name: "receiveRate") == nil)
    #expect(point.value(check: "network", name: "sendRate") == nil)
    #expect(point.value(check: "network", name: "receivedTodayBytes") == nil)
    #expect(point.value(check: "network", name: "sentTodayBytes") == nil)
    let checkup = CheckResult(checkID: "network", area: .network, outcome: .couldNotCheck(.unavailable))
    let stored = try #require(
        HistoryRecorder.point(
            from: CheckupResults(results: [
                CheckResult(
                    checkID: "processor", area: .processor, outcome: .checked([]),
                    readings: [Metric(name: "wholeMacPercent", value: 12, unit: .percent)]),
                checkup,
            ]), takenAt: start, processesPerPoint: 8))
    #expect(stored.value(check: "network", name: "receiveRate") == nil)
    #expect(stored.value(check: "processor", name: "wholeMacPercent") == 12)
}

@Test func inASimulatedHourNettopRunsOnlyOnTheProcessReadCadence() async {
    let counts = Counts()
    let collector = makeCollector(counts, store: InMemoryHistoryStore(now: { start.addingTimeInterval(3_600) }))
    await run(collector, minutes: 60, context: CollectorContext())
    #expect(counts.samples == 61)
    #expect(counts.reads == 13)
    #expect(counts.nettop == 13)
    let asleep = Counts()
    let sleeper = makeCollector(asleep, store: InMemoryHistoryStore())
    _ = await sleeper.tick(at: start, context: CollectorContext(asleep: true))
    #expect(asleep.samples == 0 && asleep.nettop == 0)
}

@Test func aGovernorThatStoppedProcessReadsAlsoSkipsNettop() async {
    let counts = Counts()
    let collector = makeCollector(counts, store: InMemoryHistoryStore())
    var now = start
    var state = CollectorState()
    for _ in 0..<10 {
        counts.processorSeconds += 60 * 0.05
        state = await collector.tick(at: now, context: CollectorContext())
        now = now.addingTimeInterval(60)
    }
    #expect(state.slowedByGovernor)
    let reads = counts.reads
    let nettop = counts.nettop
    for _ in 0..<6 {
        counts.processorSeconds += 60 * 0.05
        state = await collector.tick(at: now, context: CollectorContext())
        now = now.addingTimeInterval(60)
    }
    #expect(state.slowedByGovernor)
    #expect(counts.reads == reads)
    #expect(counts.nettop == nettop)
}

@Test func leftoverFindingAppearsThenClearsWhenTheAppOpens() async {
    let counts = Counts()
    counts.helperReceived = 0
    let collector = makeCollector(counts, store: InMemoryHistoryStore())
    var now = start
    var state = CollectorState()
    for _ in 0..<8 {
        state = await collector.tick(at: now, context: CollectorContext())
        now = now.addingTimeInterval(300)
    }
    #expect(state.leftoverFindings.map(\.id) == ["network.leftover.Photo tool"])
    counts.owner = openPhoto
    state = await collector.tick(at: now, context: CollectorContext())
    #expect(state.leftoverFindings.isEmpty)
}

@Test func aSilentGapLongerThanTheSlowIntervalIsAPause() async {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
    let midnight = calendar.date(from: DateComponents(year: 2_027, month: 1, day: 15)) ?? start
    let ledger = NetworkLedger(DayLedger(processReadInterval: .seconds(300), calendar: calendar))
    let counts = Counts()
    let collector = makeCollector(counts, store: InMemoryHistoryStore(), ledger: ledger)
    let firstAt = midnight.addingTimeInterval(10)
    let first = await collector.tick(at: firstAt, context: CollectorContext())
    #expect(first.lastLight?.networkReceivedBytes != nil)
    #expect(first.lastLight?.networkReceiveRate == nil)
    // A night is longer than the slow wait, and longer than twice the process-read interval.
    let wake = firstAt.addingTimeInterval(8 * 3_600)
    let second = await collector.tick(at: wake, context: CollectorContext())
    #expect(second.lastLight?.networkReceivedBytes != nil)
    #expect(second.lastLight?.networkSentBytes != nil)
    #expect(second.lastLight?.networkReceiveRate == nil)
    #expect(second.lastLight?.networkSendRate == nil)
    #expect(ledger.snapshot.isIncomplete(at: wake) == false)
}

@Test func anAwakeTickAfterHostDelayStillHasALiveRate() async {
    let counts = Counts()
    let collector = makeCollector(counts, store: InMemoryHistoryStore())
    let first = await collector.tick(at: start, context: CollectorContext())
    let wait = Double(first.nextInterval?.components.seconds ?? 60)
    // Host stamps the tick at the start, then sleeps with up to 10% extra delay, plus tick work.
    let delay = wait + wait / 10 + 8
    let second = await collector.tick(at: start.addingTimeInterval(delay), context: CollectorContext())
    #expect(second.lastLight?.networkReceiveRate == 2_400_000.0 / delay)
    #expect(second.lastLight?.networkSendRate == 800_000.0 / delay)
}

@Test func theFirstSampleAfterLaunchHasCountersAndNoRate() async {
    let counts = Counts()
    let collector = makeCollector(counts, store: InMemoryHistoryStore())
    let first = await collector.tick(at: start, context: CollectorContext())
    #expect(first.lastLight?.networkReceivedBytes != nil)
    #expect(first.lastLight?.networkReceiveRate == nil)
    #expect(first.lastLight?.networkSendRate == nil)
    let second = await collector.tick(at: start.addingTimeInterval(60), context: CollectorContext())
    #expect(second.lastLight?.networkReceiveRate == 2_400_000.0 / 60)
    #expect(second.lastLight?.networkSendRate == 800_000.0 / 60)
}
