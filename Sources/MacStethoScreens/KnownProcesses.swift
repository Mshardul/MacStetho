import MacStethoCore

/// A plain explanation of a process the author has checked.
public struct KnownProcess: Equatable, Sendable {
    /// What it is, in one sentence.
    public let what: String
    /// Why it matters for heat, battery or memory.
    public let why: String
}

/// The fixed table of explanations. A name that disagrees with the table's
/// owner or macOS flag gets none, so a lookalike never borrows a trusted one.
public enum KnownProcesses {
    /// The explanation for a process, or `nil` when the name is not in the table
    /// or its owner or macOS flag disagrees with the entry.
    public static func explanation(name: String, owner: OwnerApp, isSystem: Bool) -> KnownProcess? {
        entries.first { $0.name == name && $0.rule.accepts(owner: owner, isSystem: isSystem) }?.explained
    }

    /// Whether the name is one of the table's parts of macOS, whatever the process really is.
    static func isMacOSName(_ name: String) -> Bool {
        entries.contains { entry in
            if case .macOS = entry.rule { return entry.name == name }
            return false
        }
    }

    private enum Rule {
        case macOS
        case app(String)
        case noApp

        func accepts(owner: OwnerApp, isSystem: Bool) -> Bool {
            switch self {
            case .macOS:
                return isSystem
            case .app(let appName):
                if case .app(let name, _) = owner { return name == appName }
                return false
            case .noApp:
                return owner == .none && !isSystem
            }
        }
    }

    private struct Entry {
        let name: String
        let rule: Rule
        let what: String
        let why: String

        var explained: KnownProcess { KnownProcess(what: what, why: why) }
    }

    private static let entries: [Entry] = [
        Entry(
            name: "launchd", rule: .macOS,
            what: "The part of macOS that starts and watches the other programs.",
            why: "I do not touch it. It is always running."),
        Entry(
            name: "WindowServer", rule: .macOS,
            what: "It draws everything on your screen.",
            why: "I do not touch it. It gets busier with more windows and displays."),
        Entry(
            name: "kernel_task", rule: .macOS,
            what: "The core of macOS. It also keeps the Mac cool when it gets hot.",
            why: "I do not touch it. A high figure can mean the Mac is working to cool down."),
        Entry(
            name: "Google Chrome Helper (Renderer)", rule: .app("Google Chrome"),
            what: "A part of Google Chrome that runs web pages.",
            why: "It uses more while tabs are busy. Closing tabs gives some of it back."),
        Entry(
            name: "Code Helper (Renderer)", rule: .app("Visual Studio Code"),
            what: "A part of Visual Studio Code that runs its windows.",
            why: "It uses more with many windows open."),
        Entry(
            name: "Slack Helper (Renderer)", rule: .app("Slack"),
            what: "A part of Slack that runs its windows.",
            why: "It uses more with many workspaces and busy channels open."),
        Entry(
            name: "com.docker.backend", rule: .app("Docker Desktop"),
            what: "A part of Docker Desktop that runs its background services.",
            why: "It uses more while Docker Desktop is busy."),
        Entry(
            name: "node", rule: .noApp,
            what: "The program that runs JavaScript outside a browser. Developers use it for local servers.",
            why: "It uses what the script it runs asks for. Nothing here shows what that script is."),
    ]
}
