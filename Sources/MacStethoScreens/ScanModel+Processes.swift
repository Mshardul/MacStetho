import Foundation
import MacStethoCore

/// What opening and leaving the Processes page do to the reading of the process list.
extension ScanModel {
    /// The list is read on opening the page and dropped on leaving it.
    func changeProcessesPage(to page: Page) {
        if page != .processes {
            processes.release()
        } else if navigation.page != .processes {
            processes.read(limits: settings.processes)
        }
    }

    /// Reads the list again, or opens Processes from a Processor or Memory panel: on the one process in the All
    /// list, or on the Ports list.
    func openProcesses(_ command: Command) {
        navigation.apply(command)
        guard case .showInProcesses(let name, let startedAt) = command else {
            processes.read(limits: settings.processes)
            return
        }
        processes.read(limits: settings.processes) { [weak self] found in
            guard let found else { return }
            let match = found.processes.first { Self.isSame($0, name: name, startedAt: startedAt) }
            // A key no process has, so the page says "That one has stopped" instead of showing nothing.
            self?.navigation.processes.picked = match?.key ?? "stopped-\(name)"
        }
    }

    /// The same process: its name, and its start time to the second when the other page knew it.
    private static func isSame(_ process: InventoryProcess, name: String, startedAt: Date?) -> Bool {
        guard process.name == name else { return false }
        guard let startedAt else { return true }
        return process.startedAt.map { Int($0.timeIntervalSince1970) == Int(startedAt.timeIntervalSince1970) } ?? false
    }
}
