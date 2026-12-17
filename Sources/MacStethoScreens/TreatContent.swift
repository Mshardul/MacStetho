import MacStethoCore

/// One finding on the Treat page.
public struct TreatItem: Equatable, Identifiable, Sendable {
    /// The finding's identity.
    public let id: String
    /// A few words naming the problem.
    public let title: String
    /// Its numbers.
    public let summary: String
    /// Why it matters.
    public let explanation: String
    /// How much it matters.
    public let level: Level

    /// One finding as listed.
    public init(id: String, title: String, summary: String, explanation: String, level: Level) {
        self.id = id
        self.title = title
        self.summary = summary
        self.explanation = explanation
        self.level = level
    }
}

/// What the Treat page shows.
public struct TreatContent: Equatable, Sendable {
    /// Why there is nothing to list.
    public enum Empty: CaseIterable, Equatable, Sendable {
        case notChecked, couldNotCheck, switchedOff, nothingFound, allIgnored
    }

    /// The findings that are not ignored.
    public let items: [TreatItem]
    /// The id of the chosen finding.
    public let selected: String?
    /// Why the list is empty, if it is.
    public let empty: Empty?
    /// The doctor's face.
    public let mood: Mood
    /// Whether a finding can be ignored now.
    public let canIgnore: Bool
    /// What went wrong with the ignore list.
    public let message: String?
    /// The areas that were checked, in the order of the map.
    public let checked: [Area]
    /// The areas whose check could not run.
    public let failed: [Area]

    /// The page from its parts. `checked` is the areas whose checks ran, `failed` those that could not.
    public init(
        items: [TreatItem] = [], selected: String? = nil, empty: Empty? = nil, mood: Mood = .content,
        canIgnore: Bool = true, message: String? = nil, checked: [Area] = [.disk], failed: [Area] = [.disk]
    ) {
        self.checked = checked
        self.failed = failed
        self.items = items
        self.selected = selected
        self.empty = empty
        self.mood = mood
        self.canIgnore = canIgnore
        self.message = message
    }

    /// What the doctor says when nothing is chosen.
    public var speech: Speech {
        Speech(
            headline: "Here is what I found",
            body: "\(checkedLine) Choose a finding to see why it is listed.")
    }

    /// What the page says when there is nothing to list, or nil when there is a list.
    public var emptyWords: (title: String, text: String)? {
        guard let empty else { return nil }
        switch empty {
        case .notChecked: return ("Nothing checked yet", "Run a checkup first.")
        case .couldNotCheck:
            let what = Self.named(failed).map { "your \($0)" } ?? "anything"
            return ("I could not check \(what)", "Try again from Scan.")
        case .switchedOff: return ("Every check is switched off", "Switch one on in your settings file.")
        case .nothingFound:
            return ("Nothing to treat", "\(checkedLine.dropLast()), and found nothing to treat.")
        case .allIgnored: return ("Everything I found is ignored", "")
        }
    }

    /// Names what was checked, so the doctor never claims more than was looked at.
    private var checkedLine: String {
        guard let names = Self.named(checked) else { return "I checked nothing." }
        return checked.count == 1 ? "I checked only your \(names)." : "I checked your \(names)."
    }

    /// The areas in the order of the map, as "disk", "disk and memory" or "disk, processor and memory".
    private static func named(_ areas: [Area]) -> String? {
        let names = Area.allCases.filter(areas.contains).map(\.rawValue)
        guard let last = names.last else { return nil }
        return names.count == 1 ? last : "\(names.dropLast().joined(separator: ", ")) and \(last)"
    }

    @MainActor
    init(run: CheckupRun?, list: IgnoreList, chosen: String?, moodFollows: Bool) {
        let items = (run?.findings ?? []).filter { !list.hides($0) }.map(Self.item)
        let health = run?.home(list).mood ?? .content
        let results = run?.results.results ?? []
        let done = results.filter { if case .checked = $0.outcome { true } else { false } }
        let failed = results.filter { if case .couldNotCheck = $0.outcome { true } else { false } }
        self.init(
            items: items, selected: items.contains { $0.id == chosen } ? chosen : nil,
            empty: items.isEmpty ? Self.reason(run) : nil, mood: health.shown(following: moodFollows),
            canIgnore: list.state == .ready, message: list.message, checked: done.map(\.area),
            failed: failed.map(\.area))
    }

    private static func item(_ finding: Finding) -> TreatItem {
        let space = DiskReport.space(from: finding.metrics)
        return TreatItem(
            id: finding.id, title: finding.title, summary: space.isEmpty ? Format.summary(of: finding.metrics) : space,
            explanation: finding.explanation, level: finding.level)
    }

    /// The first reason that applies to an empty list.
    private static func reason(_ run: CheckupRun?) -> Empty {
        guard let run else { return .notChecked }
        let failed = run.results.results.contains { result in
            if case .couldNotCheck = result.outcome { true } else { false }
        }
        if failed { return .couldNotCheck }
        // With no checks at all, none was switched off.
        if run.results.results.isEmpty { return run.checks.isEmpty ? .notChecked : .switchedOff }
        return run.findings.isEmpty ? .nothingFound : .allIgnored
    }
}
