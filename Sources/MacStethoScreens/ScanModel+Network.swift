import Foundation
import MacStethoSettings

/// What the Network page's commands do, and what opening and leaving it do to the live reads.
extension ScanModel {
    var networkPage: NetworkPageContent {
        var checking = false
        if case .checking = stage { checking = true }
        let monitoring = background?.windowContent().monitoring ?? true
        return NetworkContent.page(
            NetworkPageInput(
                run: lastRun, keeper: network, leftoverFindings: background?.collected.leftoverFindings ?? [],
                limits: settings.network, history: history.points, historyLimits: settings.history, now: now(),
                hidden: Set((lastRun?.findings ?? []).filter(ignored.hides).map(\.id)), monitoring: monitoring,
                checking: checking))
    }

    /// The live reads start on opening the page. Leaving drops the connection list.
    func changeNetworkPage(to page: Page) {
        if page != .network {
            network.release()
        } else if navigation.page != .network {
            network.read(limits: settings.network)
        }
    }

    /// Waits until the live network reads have finished. For tests.
    public func waitForNetwork() async {
        await network.wait()
    }

    /// Does the command if it is one of the Network page's. Returns whether it was.
    func handleNetwork(_ command: Command) -> Bool {
        switch command {
        case .readNetwork:
            network.read(limits: settings.network)
        case .networkPick(let id):
            network.pick(id)
        default:
            return false
        }
        return true
    }

    /// Puts one interface sample into the shared ledger so a checkup can see today's whole-Mac total.
    func feedNetworkLedger() async {
        guard let counters = try? await interfaces.counters() else { return }
        ledger.update { $0.addInterfaceSample(counters, at: now()) }
    }
}
