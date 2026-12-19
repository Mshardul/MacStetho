import DiskSpaceCheck
import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import MemoryCheck
import ProcessorCheck
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private let gigabyte: Int64 = 1_000_000_000

/// Numbers the made-up parts count and the test changes. Used by one test at a time, on one task.
private final class Counts: @unchecked Sendable {
    var samples = 0
    var reads = 0
    var delivered: [Problem] = []
    var processorSeconds = 0.0
    var stuck = false
}

private struct FakeSampler: LightSampling {
    let counts: Counts
    func sample() async -> LightSample {
        counts.samples += 1
        return LightSample(
            takenAt: start, wholeMacPercent: 5, memoryUsedBytes: 8 * gigabyte, memoryTotalBytes: 16 * gigabyte,
            swapUsedBytes: gigabyte, pressureLevel: 0, diskFreeBytes: 200 * gigabyte, diskTotalBytes: 500 * gigabyte)
    }
}

private struct FakeProcesses: ProcessSampling {
    let counts: Counts
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples {
        counts.reads += 1
        let percent = counts.stuck ? 97.0 : 3.0
        let process = ProcessReading(
            id: 7, startedAt: start.addingTimeInterval(-3_600), name: "Photo tool", owner: .none, isSystem: false,
            processorPercent: percent, cpuSeconds: 100, memoryBytes: 500_000_000, listeningPorts: [])
        return ProcessSamples(samples: Array(repeating: [process], count: 3), coreCount: 8, takenAt: start)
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

private func makeCollector(_ counts: Counts, store: InMemoryHistoryStore) -> Collector {
    let judge = ProblemJudge(
        limits: .default, diskLevel: { $0.freeBytes < 10 * gigabyte ? .serious : nil },
        stuck: { samples in
            (samples.samples.last ?? []).filter { $0.processorPercent >= 90 }.map {
                StuckProcess(name: $0.name, startedAt: $0.startedAt, ownerName: nil)
            }
        })
    return Collector(
        sampler: FakeSampler(counts: counts), processes: FakeProcesses(counts: counts), store: store,
        deliverer: FakeDelivery(counts: counts), ownCost: FakeCost(counts: counts), judge: judge, settings: .default,
        muted: { [:] }, enabled: { [.diskFull, .stuckApp] })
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

@Test func anIdleHourReadsProcessesOnlyEveryFiveMinutesAndWritesHistoryOnce() async throws {
    let counts = Counts()
    let store = InMemoryHistoryStore(now: { start.addingTimeInterval(3_600) })
    await run(makeCollector(counts, store: store), minutes: 60, context: CollectorContext())
    #expect(counts.samples == 61)
    #expect(counts.reads == 13)
    #expect(await store.writeCount == 1)
    #expect(try await store.points(since: .distantPast).count == 5)
    // On battery the same hour makes far fewer samples, and still no more than one read each five minutes.
    let battery = Counts()
    let slowStore = InMemoryHistoryStore(now: { start.addingTimeInterval(3_600) })
    await run(makeCollector(battery, store: slowStore), minutes: 60, context: CollectorContext(onBattery: true))
    #expect(battery.samples == 13)
    #expect(battery.reads <= 13)
}

@Test func aStuckAppAlertsOnceAfterItLastsAndNeverAgain() async {
    let counts = Counts()
    counts.stuck = true
    let collector = makeCollector(counts, store: InMemoryHistoryStore())
    await run(collector, minutes: 15, context: CollectorContext())
    #expect(counts.delivered.isEmpty)
    await run(collector, minutes: 25, context: CollectorContext())
    #expect(counts.delivered.count == 1)
    #expect(counts.delivered.first?.subject == "Photo tool")
}

@Test func theGovernorBacksOffWhenTheAppCostsTooMuchAndRelaxesWhenItDoesNot() async {
    let counts = Counts()
    let collector = makeCollector(counts, store: InMemoryHistoryStore())
    var now = start
    var state = CollectorState()
    // Five percent of a core, for ten minutes.
    for _ in 0..<10 {
        counts.processorSeconds += 60 * 0.05
        state = await collector.tick(at: now, context: CollectorContext())
        now = now.addingTimeInterval(60)
    }
    #expect(state.slowedByGovernor)
    #expect(state.nextInterval == .seconds(300))
    // Then nothing for twelve minutes: the ten-minute average falls back under the limit.
    for _ in 0..<12 {
        state = await collector.tick(at: now, context: CollectorContext())
        now = now.addingTimeInterval(60)
    }
    #expect(!state.slowedByGovernor)
    #expect(state.nextInterval == .seconds(60))
}

@Test func withRecordingOffOnlyLiveReadingsAreTakenNoAlertsNoPointsNoReads() async throws {
    let counts = Counts()
    counts.stuck = true
    let store = InMemoryHistoryStore()
    let collector = makeCollector(counts, store: store)
    await run(collector, minutes: 90, context: CollectorContext(panelOpen: true, recording: false))
    #expect(counts.samples > 0)
    #expect(counts.reads == 0)
    #expect(counts.delivered.isEmpty)
    await collector.flushHistory(at: start)
    #expect(try await store.points(since: .distantPast).isEmpty)
}

@Test func asleepMeansNothingIsSampled() async {
    let counts = Counts()
    let collector = makeCollector(counts, store: InMemoryHistoryStore())
    let state = await collector.tick(at: start, context: CollectorContext(asleep: true))
    #expect(state.nextInterval == nil)
    #expect(counts.samples == 0 && counts.reads == 0)
}

private struct NoDisk: DiskSpaceReading {
    func startupDiskSpace() async throws -> DiskSpace { DiskSpace(freeBytes: 1, totalBytes: 2) }
}

private struct NoMemory: MemoryReading {
    func memory() async throws -> MemoryFacts { throw ReadError.unavailable }
}

private struct NoProcesses: ProcessSampling {
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples { throw ReadError.unavailable }
}

/// The reading names each check gives for itself, as the collector's point must repeat them.
private func checkupReadingNames() -> [String: Set<String>] {
    let memory = MemoryCheck(reader: NoMemory(), limits: .default)
    let memoryFacts = MemoryFacts(
        totalBytes: 16, usedBytes: 8, swapUsedBytes: 1, swapTotalBytes: 2, pressure: .normal, busiest: [],
        takenAt: start)
    let disk = DiskSpaceCheck(reader: NoDisk(), limits: .default)
    return [
        memory.id: Set(memory.readings(memoryFacts).map(\.name)),
        disk.id: Set(disk.readings(DiskSpace(freeBytes: 1, totalBytes: 2)).map(\.name)),
        ProcessorCheck(reader: NoProcesses(), limits: .default).id: [
            "wholeMacPercent", "busiestPercent", "stuckCount",
        ],
    ]
}

@Test func aCollectorPointUsesTheSameReadingKeysAsACheckup() throws {
    let processes = ProcessSamples(
        samples: [
            [
                ProcessReading(
                    id: 1, startedAt: start, name: "Dev server", owner: .none, isSystem: false, processorPercent: 4,
                    cpuSeconds: 1, memoryBytes: 900_000_000, listeningPorts: [3000])
            ]
        ], coreCount: 8, takenAt: start)
    let light = LightSample(
        takenAt: start, wholeMacPercent: 12, memoryUsedBytes: 8, memoryTotalBytes: 16, swapUsedBytes: 1,
        pressureLevel: 0, diskFreeBytes: 100, diskTotalBytes: 500)
    let point = try #require(
        BackgroundPoint.make(light: light, processes: processes, takenAt: start, processesPerPoint: 8))
    let expected = checkupReadingNames()
    for reading in point.readings {
        #expect(expected[reading.checkID]?.contains(reading.name) == true, "\(reading.checkID) \(reading.name)")
    }
    #expect(point.processes.first?.name == "Dev server")
    #expect(point.processes.first?.port == 3000)
    // Nothing read means nothing stored, not zeros.
    #expect(
        BackgroundPoint.make(light: LightSample(takenAt: start), processes: nil, takenAt: start, processesPerPoint: 8)
            == nil)
}
