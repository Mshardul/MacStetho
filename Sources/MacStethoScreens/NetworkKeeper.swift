import Foundation
import MacStethoCore
import MacStethoSettings
import NetworkCheck
import Observation

/// Holds the live network reads while the Network page is open.
@MainActor @Observable
final class NetworkKeeper {
    private(set) var receiveRate: Double?
    private(set) var sendRate: Double?
    private(set) var liveFailed = false
    private(set) var livePermission = false
    private(set) var appsFailed = false
    private(set) var appsPermission = false
    private(set) var connections: [String: ProcessConnections] = [:]
    private(set) var connectionsFailed = false
    private(set) var ratesByName: [String: (receive: Double, send: Double)] = [:]
    private(set) var picked: String?
    private(set) var ready = false
    private(set) var processes: [InventoryProcess] = []

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var readNumber = 0
    let ledger: NetworkLedger
    let interfaces: any InterfaceTrafficReading
    let apps: any AppTrafficReading
    let connectionsReader: any ConnectionReading
    let inventory: any ProcessInventory
    let now: @Sendable () -> Date
    let pause: @Sendable (Duration) async throws -> Void

    init(
        interfaces: any InterfaceTrafficReading, apps: any AppTrafficReading,
        connections: any ConnectionReading, inventory: any ProcessInventory, ledger: NetworkLedger,
        now: @escaping @Sendable () -> Date,
        pause: @escaping @Sendable (Duration) async throws -> Void
    ) {
        self.interfaces = interfaces
        self.apps = apps
        connectionsReader = connections
        self.inventory = inventory
        self.ledger = ledger
        self.now = now
        self.pause = pause
    }

    func read(limits: NetworkLimits) {
        task?.cancel()
        readNumber += 1
        let number = readNumber
        task = Task { await load(limits: limits, number: number) }
    }

    func pick(_ id: String?) { picked = id }

    func release() {
        task?.cancel()
        readNumber += 1
        receiveRate = nil
        sendRate = nil
        liveFailed = false
        livePermission = false
        appsFailed = false
        appsPermission = false
        connections = [:]
        connectionsFailed = false
        ratesByName = [:]
        picked = nil
        ready = false
        processes = []
    }

    func wait() async { await task?.value }

    private func load(limits: NetworkLimits, number: Int) async {
        async let rates = readRates(limits: limits)
        async let listing = readInventory()
        let live = await rates
        let found = await listing
        let traffic = await readApps(limits: limits, listing: found)
        let sockets = await readConnections(listing: found)
        guard number == readNumber else { return }
        receiveRate = live.receive
        sendRate = live.send
        liveFailed = live.failed
        livePermission = live.permission
        processes = found
        ratesByName = traffic.byName
        appsFailed = traffic.failed
        appsPermission = traffic.permission
        connections = sockets.byName
        connectionsFailed = sockets.failed
        ready = true
    }
}
