import Foundation
import MacStethoCore

/// The words of a ready Processes page.
extension ProcessesSource {
    typealias Advice = ResourcePageContent.Advice

    /// "Processes: 312 running", or while searching "Processes: 9 match "chrome"".
    var title: String {
        let query = query
        guard !query.isEmpty else { return "Processes: \(Format.count(totalFound)) running" }
        let count = matching.count
        let found = count == 0 ? "none match" : count == 1 ? "1 matches" : "\(Format.count(count)) match"
        return "Processes: \(found) \"\(query)\""
    }

    /// When the list was read.
    var subtitle: String {
        guard now.timeIntervalSince(takenAt) >= 60 else { return "Read just now." }
        return "Read at \(Format.date(takenAt, "HH:mm", in: timeZone))."
    }

    /// The doctor's one-line summary for the list shown.
    var advice: Advice {
        let listening = listening.count
        if navigation.view == .ports {
            guard listening > 0 else {
                return Advice(title: "Nothing listens", text: "No process is waiting for a connection right now.")
            }
            return Advice(
                title: "\(Self.listenCount(listening)) on a port", text: "Pick one and I will tell you what I can.")
        }
        let title = "\(Format.count(totalFound)) process\(totalFound == 1 ? "" : "es")"
        var lines = owners.isEmpty ? [] : [owners]
        if listening > 0 {
            lines.append("\(Self.listenCount(listening)) on a port. Pick one and I will tell you what I can.")
        }
        return Advice(title: title, text: lines.joined(separator: "\n"))
    }

    /// The note at the bottom left: the cap, and that some processes are hidden from the app.
    var notice: String? {
        var parts: [String] = []
        if totalFound > processes.count {
            parts.append("Showing the \(Format.count(processes.count)) busiest of \(Format.count(totalFound)).")
        }
        if processes.contains(where: Self.isPartlyHidden) {
            parts.append("Some processes are not shown to apps like me.")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// What the list says when it is empty.
    var emptyMessage: String? {
        switch navigation.view {
        case .all: return matching.isEmpty && !query.isEmpty ? "Nothing matches that." : nil
        case .ports: return listening.isEmpty ? "Nothing listens on a port." : nil
        case .byApp: return nil
        }
    }

    /// "171 belong to 24 apps, 119 are part of macOS, and 22 belong to no app."
    private var owners: String {
        let system = processes.filter(\.isSystem)
        let others = processes.filter { !$0.isSystem }
        let apps = others.compactMap { process -> String? in
            if case .app(let name, _) = process.owner { return name }
            return nil
        }
        let noApp = others.filter { $0.owner == .none }.count
        let unknown = others.filter { $0.owner == .unknown }.count
        var parts: [String] = []
        if !apps.isEmpty {
            let appCount = Set(apps).count
            parts.append("\(Self.verb(apps.count, "belongs", "belong")) to \(Self.noun(appCount, "app"))")
        }
        if !system.isEmpty { parts.append("\(Self.verb(system.count, "is", "are")) part of macOS") }
        if noApp > 0 { parts.append("\(Self.verb(noApp, "belongs", "belong")) to no app") }
        if unknown > 0 { parts.append("\(Self.verb(unknown, "has", "have")) an owner I could not tell") }
        return parts.isEmpty ? "" : Self.list(parts) + "."
    }

    private static func isPartlyHidden(_ process: InventoryProcess) -> Bool {
        process.owner == .unknown || process.startedAt == nil || process.processorPercent == nil
            || process.memoryBytes == nil || process.listeningPorts == nil
    }

    private static func listenCount(_ count: Int) -> String {
        verb(count, "listens", "listen")
    }

    /// A count and the verb that goes with it, as "1 is" or "3 are".
    private static func verb(_ count: Int, _ one: String, _ many: String) -> String {
        "\(Format.count(count)) \(count == 1 ? one : many)"
    }

    /// A count and its noun, as "1 app" or "24 apps".
    private static func noun(_ count: Int, _ word: String) -> String {
        "\(Format.count(count)) \(word)\(count == 1 ? "" : "s")"
    }

    /// "a", "a and b", or "a, b, and c".
    private static func list(_ parts: [String]) -> String {
        guard let last = parts.last else { return "" }
        guard parts.count > 1 else { return last }
        if parts.count == 2 { return "\(parts[0]) and \(last)" }
        return parts.dropLast().joined(separator: ", ") + ", and \(last)"
    }
}
