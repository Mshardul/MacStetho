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

    /// The page from its parts.
    public init(
        items: [TreatItem] = [], selected: String? = nil, empty: Empty? = nil, mood: Mood = .content,
        canIgnore: Bool = true, message: String? = nil
    ) {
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
            body: "I checked only your disk. Choose a finding to see why it is listed.")
    }

    @MainActor
    init(run: CheckupRun?, list: IgnoreList, chosen: String?, moodFollows: Bool) {
        let items = (run?.findings ?? []).filter { !list.hides($0) }.map(Self.item)
        let health = run?.home(list).mood ?? .content
        self.init(
            items: items, selected: items.contains { $0.id == chosen } ? chosen : nil,
            empty: items.isEmpty ? Self.reason(run) : nil, mood: health.shown(following: moodFollows),
            canIgnore: list.state == .ready, message: list.message)
    }

    private static func item(_ finding: Finding) -> TreatItem {
        TreatItem(
            id: finding.id, title: finding.title, summary: DiskReport.space(from: finding.metrics),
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
