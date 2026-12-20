import Foundation

/// What the Battery page's commands do, and what opening and leaving it do to the live lists.
extension ScanModel {
    var batteryPage: BatteryPageContent {
        BatteryContent.page(
            BatteryPageInput(
                run: lastRun, keeper: battery, sleepFindings: background?.collected.sleepFindings ?? [],
                limits: settings.battery, history: history.points, historyLimits: settings.history, now: now(),
                hidden: Set((lastRun?.findings ?? []).filter(ignored.hides).map(\.id))))
    }

    /// The live lists are read on opening the page and dropped on leaving it.
    func changeBatteryPage(to page: Page) {
        if page != .battery {
            battery.release()
        } else if navigation.page != .battery {
            battery.read(limits: settings.battery)
        }
        background?.windowOnProcessPage = page == .processes || page == .battery
    }

    /// Waits until the live battery lists have been read. For tests.
    public func waitForBattery() async {
        await battery.wait()
    }

    /// Does the command if it is one of the Battery page's. Returns whether it was.
    func handleBattery(_ command: Command) -> Bool {
        switch command {
        case .readBattery:
            battery.read(limits: settings.battery)
        case .batteryPick(let id):
            battery.pick(id)
        case .batteryGraph(let graph):
            battery.showCharge(graph == .today)
        default:
            return false
        }
        return true
    }
}
