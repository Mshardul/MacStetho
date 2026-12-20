import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings

/// Where the reading of the process list is.
enum ProcessesPhase: Equatable {
    case notRead, reading
    case failed(CouldNotCheckReason)
    case ready
}

/// Builds the Processes page from one reading.
enum ProcessesContent {
    private typealias Advice = ResourcePageContent.Advice

    /// The page for the reading, where the user is on it, and the time now.
    /// `leftovers` holds the names of processes the last checkup flagged as left behind: the finding ids
    /// `processor.leftover.<name>` with the prefix taken off. `history` and `historyLimits` give the memory line.
    static func page(
        snapshot: ProcessInventorySnapshot?, phase: ProcessesPhase, navigation: ProcessesNavigation,
        limits: ProcessesLimits = .default, now: Date, timeZone: TimeZone = .current, leftovers: Set<String> = [],
        history: [HistoryPoint] = [], historyLimits: HistoryLimits = .default
    ) -> ProcessesPageContent {
        switch phase {
        case .notRead:
            return notRead
        case .reading:
            return reading
        case .failed(let reason):
            return couldNotCheck(reason)
        case .ready:
            guard let snapshot else { return notRead }
            let source = ProcessesSource(
                snapshot: snapshot, maxRows: limits.maxRows, navigation: navigation, now: now, timeZone: timeZone)
            let detail = ProcessesDetail(
                leftovers: leftovers, history: history, historyLimits: historyLimits, source: source)
            return ready(source, detail: detail)
        }
    }

    private static func ready(_ source: ProcessesSource, detail: ProcessesDetail) -> ProcessesPageContent {
        let navigation = source.navigation
        let view = navigation.view
        let picked = navigation.picked.flatMap { key in source.processes.first { $0.key == key } }
        let hasStopped = navigation.picked != nil && picked == nil
        return ProcessesPageContent(
            state: .ready, title: source.title, subtitle: source.subtitle, view: view, query: navigation.query,
            sort: navigation.sort, groups: view == .byApp ? source.groups : [], rows: view == .all ? source.rows : [],
            ports: view == .ports ? source.ports : [], detail: picked.map(detail.panel),
            advice: hasStopped ? stopped : source.advice, mood: hasStopped ? .puzzled : .content,
            selected: picked?.key, notice: source.notice, emptyMessage: source.emptyMessage)
    }

    /// The pick is not in this reading: it stopped, or its number now belongs to another process.
    private static var stopped: Advice {
        Advice(
            title: "That one has stopped",
            text: "It was running when you looked on the other page.\nPick another one from the list.")
    }

    /// The page before the first reading, and while no reader is there.
    static var notRead: ProcessesPageContent {
        ProcessesPageContent(
            state: .notRead, title: "Processes", subtitle: "Not read yet.",
            advice: Advice(
                title: "I have not looked yet",
                text: "Read the list and I will show you every process, who owns it and what it listens on."),
            mood: .content)
    }

    private static var reading: ProcessesPageContent {
        ProcessesPageContent(
            state: .reading, title: "Processes", subtitle: "Reading the list.",
            advice: Advice(title: "Looking at every process", text: "This takes a couple of seconds."),
            mood: .attentive)
    }

    private static func couldNotCheck(_ reason: CouldNotCheckReason) -> ProcessesPageContent {
        let text =
            reason == .permissionDenied
            ? "I am not allowed to read the list of running processes. Allow access, then check again."
            : "I could not read the list of running processes. Try again."
        return ProcessesPageContent(
            state: .couldNotCheck(reason), title: "Processes: could not check", subtitle: "Nothing was changed.",
            advice: Advice(title: "I could not read the list", text: text), mood: .puzzled)
    }
}
