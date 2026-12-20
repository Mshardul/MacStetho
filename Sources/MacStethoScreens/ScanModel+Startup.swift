import Foundation

/// What the Startup page's commands do, and what opening and leaving it do to the reading of the list.
extension ScanModel {
    /// The list is read on opening the page and dropped on leaving it.
    func changeStartupPage(to page: Page) {
        if page != .startup {
            startup.release()
        } else if navigation.page != .startup {
            startup.read(limits: settings.processes)
        }
    }

    /// Does the command if it is one of the Startup page's. Returns whether it was.
    func handleStartup(_ command: Command) -> Bool {
        switch command {
        case .readStartup:
            startup.read(limits: settings.processes)
        case .startupPick(let id):
            startup.pick(id)
        case .startupFlip(let id, let isOn):
            // Switching off from the list asks first, unless the item's panel was already shown.
            let asks = !isOn && startup.canSwitch(id) && startup.needsQuestion(id)
            if asks { startup.ask(id) } else { startup.flip(id: id, isOn: isOn) }
        case .confirmSwitchOff:
            if let id = startup.pending { startup.flip(id: id, isOn: false) }
        case .cancelSwitchOff:
            startup.ask(nil)
        default:
            return false
        }
        return true
    }
}
