import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import NetworkCheck

@testable import MacStethoScreens

let networkMegabyte: UInt64 = 1_000_000
let networkAddress = "203.0.113.24"
let networkHost = "example.test"
let networkPath = "/Users/madeup/secret"
let networkStarted = Date(timeIntervalSince1970: 1_000)
let browserOwner = OwnerApp.app(name: "Browser", isRunning: true)
let chatOwner = OwnerApp.app(name: "Chat", isRunning: true)
let photoClosed = OwnerApp.app(name: "Photo tool", isRunning: false)

func networkDayStart() -> Date {
    Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
}

func networkAt(_ seconds: TimeInterval) -> Date { networkDayStart().addingTimeInterval(seconds) }

final class NetworkClock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

final class FakeInterfaces: InterfaceTrafficReading, @unchecked Sendable {
    var received: UInt64
    var sent: UInt64
    var error: ReadError?
    init(received: UInt64 = 10_000_000, sent: UInt64 = 4_000_000, error: ReadError? = nil) {
        self.received = received
        self.sent = sent
        self.error = error
    }
    func counters() async throws -> InterfaceCounters {
        if let error { throw error }
        received += 2_400_000
        sent += 800_000
        return InterfaceCounters(receivedBytes: received, sentBytes: sent)
    }
}

final class FakeApps: AppTrafficReading, @unchecked Sendable {
    var batches: [[AppTrafficSample]]
    var error: ReadError?
    private var index = 0
    init(_ samples: [AppTrafficSample], error: ReadError? = nil) {
        batches = [samples]
        self.error = error
    }
    init(batches: [[AppTrafficSample]], error: ReadError? = nil) {
        self.batches = batches
        self.error = error
    }
    func sample() async throws -> [AppTrafficSample] {
        if let error { throw error }
        let batch = batches[min(index, batches.count - 1)]
        index += 1
        return batch
    }
}

struct FakeConnections: ConnectionReading {
    var byProcess: [Int32: ProcessConnections]
    var error: ReadError?
    func connections(for processIDs: [Int32]) async throws -> ConnectionList {
        if let error { throw error }
        var found: [Int32: ProcessConnections] = [:]
        for id in processIDs { found[id] = byProcess[id] ?? .sockets([]) }
        return ConnectionList(byProcess: found)
    }
}

struct FakeLedgerFile: DayLedgerClearing {
    let flag: ClearedFlag
    func clear() throws { flag.cleared = true }
}

final class ClearedFlag: @unchecked Sendable {
    var cleared = false
}

func networkProcess(
    _ name: String, pid: Int32, owner: OwnerApp, isSystem: Bool = false, startedAt: Date
) -> InventoryProcess {
    InventoryProcess(
        id: pid, name: name, owner: owner, isSystem: isSystem, starter: .unknown, startedAt: startedAt,
        processorPercent: 0, memoryBytes: 1_000_000, listeningPorts: [443])
}

func networkTraffic(pid: Int32, received: UInt64, sent: UInt64 = 0) -> AppTrafficSample {
    AppTrafficSample(pid: pid, receivedBytes: received, sentBytes: sent)
}

func networkResolved(
    _ name: String, owner: OwnerApp, isSystem: Bool = false, startedAt: Date, received: UInt64, sent: UInt64 = 0
) -> ResolvedAppTraffic {
    ResolvedAppTraffic(
        name: name, startedAt: startedAt, owner: owner, isSystem: isSystem, receivedBytes: received, sentBytes: sent)
}

func networkSeeded(
    processes: [ResolvedAppTraffic], receivedToday: UInt64 = 3_300_000_000, sentToday: UInt64 = 800_000_000,
    firstAt: TimeInterval = 10
) -> DayLedger {
    var ledger = DayLedger(processReadInterval: .seconds(300))
    ledger.addInterfaceSample(InterfaceCounters(receivedBytes: 1_000, sentBytes: 200), at: networkAt(firstAt))
    ledger.addInterfaceSample(
        InterfaceCounters(receivedBytes: 1_000 + receivedToday, sentBytes: 200 + sentToday),
        at: networkAt(firstAt + 60))
    ledger.addAppSample(processes.map(networkBaseline), at: networkAt(firstAt))
    ledger.addAppSample(processes, at: networkAt(firstAt + 60))
    return ledger
}

func networkBaseline(_ process: ResolvedAppTraffic) -> ResolvedAppTraffic {
    ResolvedAppTraffic(
        name: process.name, startedAt: process.startedAt, owner: process.owner, isSystem: process.isSystem,
        receivedBytes: 0, sentBytes: 0)
}

struct NetworkScene {
    var model: ScanModel
    var ledger: NetworkLedger
    var file: ClearedFlag
    var clock: NetworkClock
}

@MainActor
func networkScene(
    processes: [InventoryProcess], apps: [AppTrafficSample], ledger: DayLedger, now: Date = networkAt(120),
    connections: [Int32: ProcessConnections] = [:], interfaceError: ReadError? = nil, appError: ReadError? = nil,
    connectionError: ReadError? = nil, appBatches: [[AppTrafficSample]]? = nil
) -> NetworkScene {
    let clock = NetworkClock(now)
    let held = NetworkLedger(ledger)
    let file = ClearedFlag()
    let interfaces = FakeInterfaces(error: interfaceError)
    let traffic =
        appBatches.map { FakeApps(batches: $0, error: appError) } ?? FakeApps(apps, error: appError)
    let inventory = FakeInventory(
        snapshot: ProcessInventorySnapshot(processes: processes, totalFound: processes.count, takenAt: now))
    let check = NetworkCheck(
        readers: NetworkCheckReaders(interfaces: interfaces, apps: traffic, processes: inventory), ledger: held,
        limits: .default, clock: NetworkCheckClock(now: { clock.now }, pause: { _ in clock.now.addTimeInterval(1) }))
    let model = ScanModel(
        settings: { _ in LoadedSettings(settings: .default, problems: []) }, checks: { _ in [FakeDisk(), check] },
        machine: FakeMachine(), ignored: FakeStore(), preferences: FakePreferences(), inventory: inventory,
        interfaces: interfaces, apps: traffic,
        connections: FakeConnections(byProcess: connections, error: connectionError), ledger: held,
        ledgerFile: FakeLedgerFile(flag: file),
        networkPause: { _ in clock.now.addTimeInterval(1) }, minimumCheckingTime: .zero, now: { clock.now })
    return NetworkScene(model: model, ledger: held, file: file, clock: clock)
}

@MainActor
func healthyNetworkScene() -> NetworkScene {
    networkScene(
        processes: [
            networkProcess("Browser", pid: 11, owner: browserOwner, startedAt: networkStarted),
            networkProcess("Chat", pid: 12, owner: chatOwner, startedAt: networkStarted),
        ],
        apps: [
            networkTraffic(pid: 11, received: 1_800_000_000, sent: 120_000_000),
            networkTraffic(pid: 12, received: 60_000_000),
        ],
        ledger: networkSeeded(processes: [
            networkResolved(
                "Browser", owner: browserOwner, startedAt: networkStarted, received: 1_800_000_000,
                sent: 120_000_000),
            networkResolved("Chat", owner: chatOwner, startedAt: networkStarted, received: 60_000_000),
        ]),
        connections: [
            11: .sockets([
                NetworkConnection(
                    remoteAddress: networkAddress, remotePort: 443, localPort: 51_000, transport: .tcp)
            ])
        ])
}

@MainActor
func openNetwork(_ scene: NetworkScene) async {
    await scene.model.open()
    scene.model.send(.select(.network))
    await scene.model.waitForNetwork()
}

final class PanelFakes: @unchecked Sendable {
    var now = Date(timeIntervalSince1970: 1_800_000_000)
    var received: UInt64 = 10_000_000
    var sent: UInt64 = 4_000_000
}

struct RateSampler: LightSampling {
    let fakes: PanelFakes
    func sample() async -> LightSample {
        LightSample(
            takenAt: fakes.now, wholeMacPercent: 6, memoryUsedBytes: 6_000_000_000, memoryTotalBytes: 16_000_000_000,
            swapUsedBytes: 0, pressureLevel: 0, diskFreeBytes: 200_000_000_000, diskTotalBytes: 500_000_000_000,
            batteryPercent: 64, onBattery: true, capacityPercent: 88, networkReceivedBytes: fakes.received,
            networkSentBytes: fakes.sent)
    }
}

struct SilentProcesses: ProcessSampling {
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples { throw ReadError.unavailable }
}
struct SilentDelivery: AlertDelivering { func deliver(_ problem: Problem) async {} }
struct SilentCost: OwnCostReader { func read() -> OwnCost { OwnCost(residentBytes: 1, processorSeconds: 0) } }
struct SilentLogin: LoginControlling {
    var state: LoginState { .off }
    func set(_ isOn: Bool) throws {}
}
struct SilentPermission: AlertPermissionControlling {
    func current() async -> AlertPermission { .notAsked }
    func request() async -> AlertPermission { .allowed }
}

@MainActor
func panelAfterTicks(_ scan: ScanModel) async -> MenuPanelContent {
    let fakes = PanelFakes()
    let rules = AlertRules()
    let collector = Collector(
        sampler: RateSampler(fakes: fakes), processes: SilentProcesses(), store: InMemoryHistoryStore(),
        deliverer: SilentDelivery(), ownCost: SilentCost(),
        judge: ProblemJudge(limits: .default, diskLevel: { _ in nil }, stuck: { _ in [] }), settings: .default,
        muted: { rules.muted() }, enabled: { rules.enabled() })
    let background = BackgroundModel(
        scan: scan, collector: collector, rules: rules, login: SilentLogin(), permissions: SilentPermission(),
        now: { fakes.now })
    await background.start()
    background.windowOpened()
    _ = await background.tick(CollectorContext())
    fakes.now = fakes.now.addingTimeInterval(1)
    fakes.received += 2_400_000
    fakes.sent += 800_000
    _ = await background.tick(CollectorContext())
    return background.panel()
}
