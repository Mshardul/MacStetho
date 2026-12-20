import Foundation

/// What the Startup page's commands do, and what opening and leaving it do to the reading of the list.
extension ScanModel {
    /// The list is read on opening the page and dropped on leaving it.
    func changeStartupPage(to page: Page) {
        if page != .startup {
            startup.release()
            pendingStartupPick = nil
        } else if navigation.page != .startup {
            startup.read(limits: settings.processes)
        }
    }

    /// Opens Startup and, after the list is ready, picks `label` if it is there.
    public func openStartup(picking label: String?) {
        pendingStartupPick = label
        if navigation.page != .startup {
            send(.select(.startup))
        } else if startup.phase != .ready && startup.phase != .reading {
            startup.read(limits: settings.processes)
        }
        Task { await waitForStartup() }
    }

    /// Picks the item a notification named, if the ready list holds it.
    func applyPendingStartupPick() {
        guard let label = pendingStartupPick else { return }
        pendingStartupPick = nil
        guard startup.phase == .ready, startup.snapshot?.items.contains(where: { $0.id == label }) == true
        else { return }
        startup.pick(label)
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
