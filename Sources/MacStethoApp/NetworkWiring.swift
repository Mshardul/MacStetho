import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoSettings
import MacStethoSystem
import NetworkCheck

/// The real network readers and the one day ledger, shared by the window, the checkup and the collector. One
/// `nettop` reader means `nettop` runs once at a time, and one ledger means everyone adds to the same day. An
/// unreadable ledger file starts an empty day and is left alone. Checked by hand, never by tests.
struct NetworkWiring: Sendable {
    let interfaces = SystemInterfaceTrafficReader()
    let apps = SystemAppTrafficReader()
    let connections = SystemConnectionReader()
    let inventory = SystemProcessInventory()
    let file = DayLedgerFile(processReadInterval: Self.processReadInterval)
    let ledger: NetworkLedger

    private static let processReadInterval = Duration.seconds(300)

    init() {
        ledger = NetworkLedger((try? file.load()) ?? DayLedger(processReadInterval: Self.processReadInterval))
    }

    /// Writes today's ledger now, as the app quits.
    func saveNow() {
        try? file.save(ledger.snapshot)
    }

    /// The checkup's network check. The shared `nettop` reader follows the timeout in the settings.
    func check(limits: NetworkLimits) -> NetworkCheck {
        apps.use(timeoutSeconds: limits.nettopTimeoutSeconds)
        return NetworkCheck(
            readers: NetworkCheckReaders(interfaces: interfaces, apps: apps, processes: inventory), ledger: ledger,
            limits: limits)
    }

    /// What the collector needs, saving the ledger whenever it writes the history.
    func collectorParts(limits: NetworkLimits) -> NetworkCollectorParts {
        let file = file
        apps.use(timeoutSeconds: limits.nettopTimeoutSeconds)
        return NetworkCollectorParts(
            apps: apps, inventory: inventory, ledger: ledger, limits: limits, save: { try? file.save($0) })
    }
}
