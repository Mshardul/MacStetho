import Foundation
import MacStethoCore
import MacStethoSettings
import NetworkCheck
import Testing

private let megabyte: UInt64 = 1_000_000
private let photoTool = OwnerApp.app(name: "Photo tool", isRunning: false)
private let openBrowser = OwnerApp.app(name: "Browser", isRunning: true)

private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
    return calendar
}

private func dayStart() -> Date {
    utcCalendar().date(from: DateComponents(year: 2_026, month: 12, day: 20)) ?? Date(timeIntervalSince1970: 0)
}

private func at(_ seconds: TimeInterval) -> Date { dayStart().addingTimeInterval(seconds) }

private final class FakeClock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }

    func pause(_ duration: Duration) async {
        let parts = duration.components
        now.addTimeInterval(
            TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / 1_000_000_000_000_000_000)
    }
}

private final class FakeInterfaces: InterfaceTrafficReading, @unchecked Sendable {
    var samples: [InterfaceCounters]
    var error: ReadError?
    private var index = 0

    init(samples: [InterfaceCounters] = rateSamples(), error: ReadError? = nil) {
        self.samples = samples
        self.error = error
    }

    func counters() async throws -> InterfaceCounters {
        if let error { throw error }
        let sample = samples[min(index, samples.count - 1)]
        index += 1
        return sample
    }
}

private struct FakeApps: AppTrafficReading {
    var samples: [AppTrafficSample]
    var error: ReadError?
    func sample() async throws -> [AppTrafficSample] {
        if let error { throw error }
        return samples
    }
}

private struct FakeProcesses: ProcessInventory {
    var processes: [InventoryProcess]
    func inventory(limit: Int, gap: Duration) async throws -> ProcessInventorySnapshot {
        ProcessInventorySnapshot(processes: processes, totalFound: processes.count, takenAt: at(80))
    }
}

private func process(
    _ name: String, pid: Int32, owner: OwnerApp, isSystem: Bool = false, startedAt: Date
) -> InventoryProcess {
    InventoryProcess(
        id: pid, name: name, owner: owner, isSystem: isSystem, starter: .unknown, startedAt: startedAt,
        processorPercent: 0, memoryBytes: 1_000_000, listeningPorts: [])
}

private func traffic(pid: Int32, received: UInt64) -> AppTrafficSample {
    AppTrafficSample(pid: pid, receivedBytes: received, sentBytes: 0)
}

private func resolved(
    _ name: String, owner: OwnerApp, isSystem: Bool = false, startedAt: Date, received: UInt64
) -> ResolvedAppTraffic {
    ResolvedAppTraffic(
        name: name, startedAt: startedAt, owner: owner, isSystem: isSystem, receivedBytes: received, sentBytes: 0)
}

private func makeLedger() -> DayLedger {
    DayLedger(processReadInterval: .seconds(60), calendar: utcCalendar())
}

private func seededLedger(
    processes: [ResolvedAppTraffic], receivedToday: UInt64 = 4_100_000_000, sentToday: UInt64 = 0
) -> DayLedger {
    var ledger = makeLedger()
    ledger.addInterfaceSample(InterfaceCounters(receivedBytes: 1_000, sentBytes: 200), at: at(10))
    ledger.addInterfaceSample(
        InterfaceCounters(receivedBytes: 1_000 + receivedToday, sentBytes: 200 + sentToday), at: at(70))
    ledger.addAppSample(processes.map(baseline), at: at(10))
    ledger.addAppSample(processes, at: at(70))
    return ledger
}

private func baseline(_ process: ResolvedAppTraffic) -> ResolvedAppTraffic {
    ResolvedAppTraffic(
        name: process.name, startedAt: process.startedAt, owner: process.owner, isSystem: process.isSystem,
        receivedBytes: 0, sentBytes: 0)
}

private func rateSamples() -> [InterfaceCounters] {
    [
        InterfaceCounters(receivedBytes: 10_000_000, sentBytes: 4_000_000),
        InterfaceCounters(receivedBytes: 12_400_000, sentBytes: 4_800_000),
    ]
}

private func run(
    ledger: DayLedger, processes: [InventoryProcess], apps: [AppTrafficSample],
    interfaces: FakeInterfaces = FakeInterfaces(), appError: ReadError? = nil
) async -> CheckResult {
    let clock = FakeClock(at(80))
    let check = NetworkCheck(
        readers: NetworkCheckReaders(
            interfaces: interfaces, apps: FakeApps(samples: apps, error: appError),
            processes: FakeProcesses(processes: processes)),
        ledger: NetworkLedger(ledger), limits: .default,
        clock: NetworkCheckClock(now: { clock.now }, pause: clock.pause))
    return await check.run()
}

private func findings(_ result: CheckResult) -> [Finding] {
    guard case .checked(let found) = result.outcome else { return [] }
    return found
}

@Test func healthyRankingByBytesToday() async {
    let started = at(-3_600)
    let chatOwner = OwnerApp.app(name: "Chat", isRunning: true)
    let ledger = seededLedger(
        processes: [
            resolved("Browser", owner: openBrowser, startedAt: started, received: 1_800_000_000),
            resolved("Chat", owner: chatOwner, startedAt: started, received: 60_000_000),
        ], receivedToday: 1_860_000_000)
    let result = await run(
        ledger: ledger,
        processes: [
            process("Browser", pid: 11, owner: openBrowser, startedAt: started),
            process("Chat", pid: 12, owner: chatOwner, startedAt: started),
        ],
        apps: [traffic(pid: 11, received: 1_800_000_000), traffic(pid: 12, received: 60_000_000)])
    #expect(result.outcome == .checked([]))
    #expect(result.details?.rows.map(\.name) == ["Browser", "Chat"])
    #expect(result.readings.contains { $0.name == "leftoverCount" && $0.value == 0 })
}

@Test func leftoverClosedAppOverTheFloorIsFlagged() async throws {
    let started = at(-3_600)
    let helper = resolved("Photo tool helper", owner: photoTool, startedAt: started, received: 60 * megabyte)
    let result = await run(
        ledger: seededLedger(processes: [helper]),
        processes: [process("Photo tool helper", pid: 21, owner: photoTool, startedAt: started)],
        apps: [traffic(pid: 21, received: 80 * megabyte)])
    let finding = try #require(findings(result).first)
    #expect(findings(result).map(\.id) == ["network.leftover.Photo tool"])
    #expect(finding.level == .needsAttention && finding.actions.isEmpty)
    #expect(finding.explanation.contains("Photo tool helper") && finding.explanation.contains("Photo tool"))
    #expect(finding.explanation.localizedCaseInsensitiveContains("closed"))
    #expect(!finding.explanation.contains("203.0.113"))
    #expect(result.readings.contains { $0.name == "leftoverCount" && $0.value == 1 })
}

@Test func leftoverUnderTheFloorIsNotFlagged() async {
    let started = at(-3_600)
    let helper = resolved("Photo tool helper", owner: photoTool, startedAt: started, received: 20 * megabyte)
    let result = await run(
        ledger: seededLedger(processes: [helper]),
        processes: [process("Photo tool helper", pid: 21, owner: photoTool, startedAt: started)],
        apps: [traffic(pid: 21, received: 40 * megabyte)])
    #expect(result.outcome == .checked([]))
}

@Test func systemProcessIsNotFlagged() async {
    let started = at(-3_600)
    let closedSystem = OwnerApp.app(name: "macOS helper", isRunning: false)
    let daemon = resolved(
        "nsurlsessiond", owner: closedSystem, isSystem: true, startedAt: started, received: 80 * megabyte)
    let result = await run(
        ledger: seededLedger(processes: [daemon]),
        processes: [process("nsurlsessiond", pid: 31, owner: closedSystem, isSystem: true, startedAt: started)],
        apps: [traffic(pid: 31, received: 160 * megabyte)])
    #expect(result.outcome == .checked([]))
}

@Test func busyOpenAppIsNotFlagged() async {
    let started = at(-3_600)
    let browser = resolved("Browser", owner: openBrowser, startedAt: started, received: 800 * megabyte)
    let result = await run(
        ledger: seededLedger(processes: [browser]),
        processes: [process("Browser", pid: 11, owner: openBrowser, startedAt: started)],
        apps: [traffic(pid: 11, received: 1_600 * megabyte)])
    #expect(result.outcome == .checked([]))
    #expect(result.details?.rows.map(\.name) == ["Browser"])
}

@Test func couldNotCheck() async {
    let started = at(-3_600)
    let helper = resolved("Photo tool helper", owner: photoTool, startedAt: started, received: 60 * megabyte)
    let listing = [process("Photo tool helper", pid: 21, owner: photoTool, startedAt: started)]
    let ledger = seededLedger(processes: [helper])
    let refused = await run(
        ledger: ledger, processes: listing, apps: [traffic(pid: 21, received: 80 * megabyte)],
        interfaces: FakeInterfaces(error: .permissionDenied))
    #expect(refused.outcome == .couldNotCheck(.permissionDenied))
    let nettop = await run(ledger: ledger, processes: listing, apps: [], appError: .unavailable)
    #expect(nettop.outcome == .couldNotCheck(.unavailable))
}

@Test func leftoverUsesTheClosedPortionNotTheWholeDayTotal() async {
    let started = at(-3_600)
    var ledger = makeLedger()
    ledger.addInterfaceSample(InterfaceCounters(receivedBytes: 1_000, sentBytes: 200), at: at(10))
    ledger.addInterfaceSample(InterfaceCounters(receivedBytes: 4_101_000_000, sentBytes: 200), at: at(70))
    let open = OwnerApp.app(name: "Photo tool", isRunning: true)
    ledger.addAppSample(
        [resolved("Photo tool helper", owner: open, startedAt: started, received: 0)], at: at(10))
    ledger.addAppSample(
        [resolved("Photo tool helper", owner: open, startedAt: started, received: 200 * megabyte)], at: at(40))
    ledger.addAppSample(
        [resolved("Photo tool helper", owner: photoTool, startedAt: started, received: 200 * megabyte)],
        at: at(70))
    let result = await run(
        ledger: ledger,
        processes: [process("Photo tool helper", pid: 21, owner: photoTool, startedAt: started)],
        apps: [traffic(pid: 21, received: 210 * megabyte)])
    #expect(result.outcome == .checked([]))
}

@Test func reportLineHasNumbersOnly() async {
    let started = at(-3_600)
    let browser = resolved("Browser", owner: openBrowser, startedAt: started, received: 1_800_000_000)
    let result = await run(
        ledger: seededLedger(processes: [browser], receivedToday: 3_300_000_000, sentToday: 800_000_000),
        processes: [process("Browser", pid: 11, owner: openBrowser, startedAt: started)],
        apps: [traffic(pid: 11, received: 1_800_000_000)])
    let expected: [ReportLine.Part] = [
        // The two live-rate samples are written to the day total too: 3.2 MB on top of the seeded 4.1 GB.
        .decimalGigabytes(4_103_200_000), .words("GB today,"), .megabytesPerSecond(2_400_000),
        .words("MB/s down,"), .megabytesPerSecond(800_000), .words("MB/s up"),
    ]
    #expect(result.report.map { "\($0.label)" } == ["Network"])
    #expect(result.report.first?.parts == expected)
    #expect(result.readings.map(\.name).contains("receivedTodayBytes"))
    #expect(result.readings.map(\.name).contains("dayIncomplete"))
}
