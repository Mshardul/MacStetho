import Foundation
import MacStethoCore

extension ResourcePageContent {
    /// The Processor or Memory page, before anything has been checked.
    public static func notChecked(_ page: Page) -> ResourcePageContent {
        message(ResourceKind(page: page), .notChecked)
    }

    /// The page for `page` (processor or memory) from the last checkup. `picked` is the row chosen, if any.
    @MainActor
    init(
        page: Page, run: CheckupRun?, isChecking: Bool, list: IgnoreList, picked: String?, now: Date,
        moodFollows: Bool = true, graph: TrendGraph? = nil, timeZone: TimeZone = .current
    ) {
        let kind = ResourceKind(page: page)
        guard !isChecking else {
            self = Self.message(kind, .checking)
            return
        }
        guard let run else {
            self = Self.message(kind, .notChecked)
            return
        }
        guard !run.disabled.contains(kind.checkID) else {
            self = Self.message(kind, .switchedOff)
            return
        }
        guard let result = run.result(for: kind.checkID) else {
            self = Self.message(kind, .notChecked)
            return
        }
        if case .couldNotCheck(let reason) = result.outcome {
            self = Self.message(kind, .couldNotCheck(reason))
            return
        }
        let hidden = Set(run.findings.filter(list.hides).map(\.id))
        let source = ResourceSource(kind: kind, result: result, hidden: hidden, now: now, timeZone: timeZone)
        self = Self.ready(source, picked: picked, moodFollows: moodFollows, graph: graph)
    }

    private static func ready(
        _ source: ResourceSource, picked: String?, moodFollows: Bool, graph: TrendGraph?
    ) -> ResourcePageContent {
        let detail = source.detail(picked: picked)
        let health = source.shown.isEmpty ? Mood.content : .worried
        let empty = TrendGraph(title: "", yLabels: [], dots: [], emptyMessage: nil)
        return ResourcePageContent(
            state: .ready(calm: source.shown.isEmpty), title: source.title, subtitle: source.subtitle,
            rows: source.pageRows, advice: source.advice, detail: detail, selected: detail == nil ? nil : picked,
            mood: health.shown(following: moodFollows), graph: graph ?? empty)
    }

    /// A page with a message and no list.
    private static func message(_ kind: ResourceKind, _ state: State) -> ResourcePageContent {
        let noun = kind.noun
        let name = noun.capitalized
        switch state {
        case .checking:
            return ResourcePageContent(
                state: state, title: name, subtitle: "You can keep working.",
                advice: Advice(title: "I am looking", text: "I am checking your \(noun) with the rest of your Mac."))
        case .switchedOff:
            return ResourcePageContent(
                state: state, title: name, subtitle: "Switched off.",
                advice: Advice(
                    title: "The \(noun) check is switched off", text: "It is switched off in your settings file."))
        case .couldNotCheck(let reason):
            return ResourcePageContent(
                state: state, title: "\(name): could not check", subtitle: "Nothing was changed.",
                advice: Advice(title: "I could not check the \(noun)", text: kind.unread(reason)))
        default:
            return ResourcePageContent(
                state: .notChecked, title: name, subtitle: "Not checked yet.",
                advice: Advice(title: "I have not looked yet", text: kind.firstLook))
        }
    }
}

extension ResourceKind {
    init(page: Page) {
        self = page == .memory ? .memory : .processor
    }

    /// What the page says before the first checkup.
    var firstLook: String {
        let what = self == .processor ? "is using the processor" : "is filling your memory"
        return "Run a checkup and I will tell you what \(what)."
    }

    /// What the page says when the check could not run.
    func unread(_ reason: CouldNotCheckReason) -> String {
        let refused = reason == .permissionDenied
        switch self {
        case .processor:
            return refused
                ? "macOS did not let me read the list of running apps."
                : "I could not read the list of running apps. Try again."
        case .memory:
            return refused
                ? "macOS did not let me read how much memory is in use."
                : "I could not read how much memory is in use. Try again."
        }
    }
}
