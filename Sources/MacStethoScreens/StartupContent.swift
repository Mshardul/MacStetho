import Foundation
import MacStethoCore

/// Where the reading of the startup list is.
enum StartupPhase: Equatable {
    case notRead, reading
    case failed(CouldNotCheckReason)
    case ready
}

/// What the page needs from the keeper besides the reading.
struct StartupState {
    /// Memory held by running processes, by executable name. Nil when the process list could not be read; a nil
    /// value inside means a process matched but its figure was refused.
    var memory: [String: Int64?]?
    var picked: String?
    /// The item whose switch-off is being asked about.
    var pending: String?
    /// What to say at the bottom left about the last switch, if anything.
    var message: String?
}

/// Builds the Startup page from one reading.
enum StartupContent {
    private typealias Advice = ResourcePageContent.Advice
    private typealias Fact = ResourcePageContent.Fact
    typealias Row = StartupPageContent.Row

    /// The page for the reading and where the user is on it.
    static func page(snapshot: StartupSnapshot?, phase: StartupPhase, state: StartupState) -> StartupPageContent {
        switch phase {
        case .notRead: return notRead
        case .reading: return reading
        case .failed(let reason): return couldNotCheck(reason)
        case .ready:
            guard let snapshot else { return notRead }
            return ready(snapshot, state)
        }
    }

    /// The page before the first reading.
    static var notRead: StartupPageContent {
        StartupPageContent(
            state: .notRead, title: "Startup", subtitle: "Not read yet.",
            advice: Advice(
                title: "I have not looked yet", text: "Read the list and I will show you what starts on its own."))
    }

    private static var reading: StartupPageContent {
        StartupPageContent(
            state: .reading, title: "Startup", subtitle: "Reading the list.",
            advice: Advice(title: "Looking at what starts", text: "This takes a couple of seconds."),
            mood: .attentive)
    }

    private static func couldNotCheck(_ reason: CouldNotCheckReason) -> StartupPageContent {
        StartupPageContent(
            state: .couldNotCheck(reason), title: "Startup: could not check", subtitle: "Nothing was changed.",
            advice: Advice(
                title: "I could not read the list",
                text: StartupWords.couldNotCheck(permission: reason == .permissionDenied)),
            mood: .puzzled)
    }

    private static func ready(_ snapshot: StartupSnapshot, _ state: StartupState) -> StartupPageContent {
        let items = snapshot.items
        let picked = state.picked.flatMap { id in items.first { $0.id == id } }
        let asking = state.pending.flatMap { id in items.first { $0.id == id } }
        var notices: [String] = []
        if snapshot.unreadable > 0 { notices.append(StartupWords.unreadable(snapshot.unreadable)) }
        notices.append(StartupWords.loginItemsNote)
        if let message = state.message { notices.insert(message, at: 0) }
        return StartupPageContent(
            state: .ready, title: title(items.count), subtitle: subtitle(items, state.memory),
            rows: items.map { row($0, state.memory) }, selected: picked?.id,
            panel: picked.map { panel($0, state.memory) }, advice: advice(items),
            mood: asking == nil ? .content : .overjoyed,
            notices: notices, dialog: asking.map(dialog), emptyMessage: items.isEmpty ? StartupWords.nothingFound : nil)
    }

    // MARK: Words

    private static func title(_ count: Int) -> String {
        switch count {
        case 0: "Startup: nothing found"
        case 1: "Startup: 1 thing starts on its own"
        default: "Startup: \(Format.count(count)) things start on their own"
        }
    }

    private static func advice(_ items: [StartupItem]) -> Advice {
        guard !items.isEmpty else {
            return Advice(title: "Nothing found", text: "That covers only the folders I look in.")
        }
        let gone = items.count { $0.programExists == false }
        var text = "Each of these runs before you ask for it."
        if gone > 0 {
            text += "\n\(Format.count(gone)) of them \(gone == 1 ? "has a program" : "have programs") not on this Mac."
        }
        return Advice(title: "What starts on its own", text: text)
    }

    private static func row(_ item: StartupItem, _ memory: [String: Int64?]?) -> Row {
        Row(
            id: item.id, name: item.name, note: note(item), memory: memoryText(item, memory), isOn: item.isOn,
            canSwitch: item.source == .user)
    }

    /// What it belongs to, and that its program is gone when that is so.
    private static func note(_ item: StartupItem) -> String {
        item.programExists == false ? "\(owner(item)), \(StartupWords.programMissing)" : owner(item)
    }

    private static func owner(_ item: StartupItem) -> String {
        switch item.owner {
        case .app(let name, _): name
        case .none: "no app"
        case .unknown: "owner not known"
        }
    }

    private static func memoryText(_ item: StartupItem, _ memory: [String: Int64?]?) -> String {
        guard let memory, let name = item.executableName else { return StartupWords.notShown }
        guard let found = memory[name] else { return StartupWords.notRunning }
        return found.map { Format.memoryAmount(Double($0)) } ?? StartupWords.notShown
    }

    private static func subtitle(_ items: [StartupItem], _ memory: [String: Int64?]?) -> String {
        guard !items.isEmpty else { return "Read just now." }
        guard memory != nil else { return "I could not read what is running, so memory is not shown." }
        let shown = items.compactMap { item -> Int64?? in
            guard let name = item.executableName, let found = memory?[name] else { return .none }
            return .some(found)
        }
        guard !shown.isEmpty else { return "None of them is running now." }
        let total = shown.compactMap { $0 }.reduce(0, +)
        let atLeast = items.contains { memoryText($0, memory) == StartupWords.notShown }
        return "They use \(atLeast ? "at least " : "")\(Format.memoryAmount(Double(total))) of memory together."
    }

    private static func panel(_ item: StartupItem, _ memory: [String: Int64?]?) -> StartupPageContent.Panel {
        var facts = [
            Fact(label: "Belongs to", value: owner(item)),
            Fact(label: "Starts", value: StartupWords.startsFor(item.source)),
            Fact(label: "Memory", value: memoryText(item, memory)),
        ]
        if item.programExists == false { facts.append(Fact(label: "Program", value: "it is not on this Mac")) }
        let canSwitch = item.source == .user
        return StartupPageContent.Panel(
            title: item.name, tag: "Careful", why: StartupWords.unknown, lose: canSwitch ? StartupWords.lose : "",
            facts: facts, instructions: canSwitch ? nil : StartupWords.instructions,
            status: canSwitch && !item.isOn ? StartupWords.stillRuns : nil, canSwitchOff: canSwitch && item.isOn,
            canSwitchOn: canSwitch && !item.isOn)
    }

    private static func dialog(_ item: StartupItem) -> StartupPageContent.Dialog {
        StartupPageContent.Dialog(
            title: "Switch off \(item.name)?", text: StartupWords.lose, confirm: "Switch off", cancel: "Keep it on")
    }
}
