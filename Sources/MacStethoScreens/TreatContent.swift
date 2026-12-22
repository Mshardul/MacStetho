import MacStethoCore
import MacStethoTreatment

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
    /// How much removing it can cost, for a finding that can be treated here. Nil for one that cannot.
    public let risk: Risk?
    /// The space its items hold.
    public let bytes: Int64
    /// Whether it is picked for treatment.
    public let picked: Bool
    /// Whether it can be picked now. Off for a finding listed from before the last treatment.
    public let canPick: Bool

    /// One finding as listed. `canPick` is, unless given, whether it can be treated here at all.
    public init(
        id: String, title: String, summary: String, explanation: String, level: Level, risk: Risk? = nil,
        bytes: Int64 = 0, picked: Bool = false, canPick: Bool? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.explanation = explanation
        self.level = level
        self.risk = risk
        self.bytes = bytes
        self.picked = picked
        self.canPick = canPick ?? (risk != nil)
    }
}

/// What the Treat page shows.
public struct TreatContent: Equatable, Sendable {
    /// Why there is nothing to list.
    public enum Empty: CaseIterable, Equatable, Sendable {
        case notChecked, couldNotCheck, switchedOff, nothingFound, allIgnored
    }

    /// Where the treatment is.
    public enum Step: Equatable, Sendable {
        /// The list, with what is picked and the total box.
        case picking
        /// The list with the consent dialog over it.
        case confirming(TreatConfirm)
        /// Removing, one item at a time.
        case treating(TreatProgressWords)
        /// Done or partly done.
        case done(TreatDone)
        /// Nothing was removed, for this reason.
        case refused(Refusal)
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
    /// Where the treatment is.
    public let step: Step
    /// The total box, when a finding can be picked.
    public let total: TreatTotal?
    /// The items inside the chosen finding, by name and size. A project is named by its folder name only.
    public let chosenItems: [TreatLine]
    /// Whether the "What happened" dialog of a partly done result is open.
    public let showingDetails: Bool
    /// Whether "Select all safe" has something to pick.
    public let canSelectAllSafe: Bool
    /// What the page shows instead of the list once Done is pressed, until a checkup started after the
    /// treatment is shown. Nil otherwise.
    public let afterTreatment: TreatAfter?
    /// Why nothing can be removed now, such as an unreadable ignore list, shown with "Try again". Nil when fine.
    public let listProblem: String?

    /// The page from its parts. `checked` is the areas whose checks ran, `failed` those that could not.
    public init(
        items: [TreatItem] = [], selected: String? = nil, empty: Empty? = nil, mood: Mood = .content,
        canIgnore: Bool = true, message: String? = nil, checked: [Area] = [.disk], failed: [Area] = [.disk],
        step: Step = .picking, total: TreatTotal? = nil, chosenItems: [TreatLine] = [],
        showingDetails: Bool = false, canSelectAllSafe: Bool = false, afterTreatment: TreatAfter? = nil,
        listProblem: String? = nil
    ) {
        self.afterTreatment = afterTreatment
        self.listProblem = listProblem
        self.checked = checked
        self.failed = failed
        self.items = items
        self.selected = selected
        self.empty = empty
        self.mood = mood
        self.canIgnore = canIgnore
        self.message = message
        self.step = step
        self.total = total
        self.chosenItems = chosenItems
        self.showingDetails = showingDetails
        self.canSelectAllSafe = canSelectAllSafe
    }

    /// What the doctor says when nothing is chosen.
    public var speech: Speech {
        Speech(
            headline: "Here is what I found",
            body: "\(checkedLine) Choose a finding to see why it is listed.")
    }

    /// Whether the list is hidden because it is from before the last treatment.
    public var staleSinceTreatment: Bool { afterTreatment != nil }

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
    init(run: CheckupRun?, list: IgnoreList, chosen: String?, moodFollows: Bool, keeper: TreatKeeper) {
        // After a treatment, nothing from the old checkup is listed, so nothing stale can be picked again.
        let shown = keeper.stale ? [] : (run?.findings ?? []).filter { !list.hides($0) }
        let cleanup = run?.cleanupItems ?? []
        let entries = Set(list.entries.map(\.id))
        let items = shown.map { Self.item($0, cleanup: cleanup, ignored: entries, picked: keeper.picked) }
        let open = list.state == .ready
        let health = run?.home(list).mood ?? .content
        let results = run?.results.results ?? []
        let done = results.filter { if case .checked = $0.outcome { true } else { false } }
        let failed = results.filter { if case .couldNotCheck = $0.outcome { true } else { false } }
        let selected = items.contains { $0.id == chosen } ? chosen : nil
        let free = run?.freeBytes
        let titles = Dictionary(shown.map { ($0.id, $0.title) }) { first, _ in first }
        self.init(
            items: items, selected: selected, empty: items.isEmpty && !keeper.stale ? Self.reason(run) : nil,
            mood: health.shown(following: moodFollows), canIgnore: list.state == .ready, message: list.message,
            checked: done.map(\.area), failed: failed.map(\.area), step: Self.step(keeper, titles: titles, free: free),
            total: Self.total(items, free: free, open: open), chosenItems: Self.lines(in: selected, cleanup),
            showingDetails: keeper.showingDetails,
            canSelectAllSafe: open && items.contains { $0.canPick && $0.risk == .safe && !$0.picked },
            afterTreatment: keeper.stale ? TreatWords.afterTreatment : nil,
            listProblem: list.state == .unreadable ? TreatWords.refused(listUnreadable: true).text : nil)
    }

    /// One finding as listed, picked if it can be.
    private static func item(
        _ finding: Finding, cleanup: [CleanupItem], ignored: Set<String>, picked: Set<String>
    ) -> TreatItem {
        let inside = cleanup.filter { $0.findingID == finding.id }
        let bytes = inside.reduce(Int64(0)) { $0 + $1.bytes }
        let risk = risk(of: finding, items: cleanup, ignored: ignored)
        let space = DiskReport.space(from: finding.metrics)
        let listed = space.isEmpty ? Format.summary(of: finding.metrics) : space
        return TreatItem(
            id: finding.id, title: finding.title, summary: risk == nil ? listed : TreatWords.size(bytes),
            explanation: finding.explanation, level: finding.level, risk: risk, bytes: bytes,
            picked: risk != nil && picked.contains(finding.id))
    }

    /// How much treating a finding can cost: the worst of its action and its items. Nil when it holds no items
    /// or is on the ignore list at any level, because then nothing in it is ever removed. An unknown action is
    /// Careful, never Safe. Selecting all safe uses this same rule.
    static func risk(of finding: Finding, items: [CleanupItem], ignored: Set<String>) -> Risk? {
        let inside = items.filter { $0.findingID == finding.id }
        guard !inside.isEmpty, !ignored.contains(finding.id) else { return nil }
        let risks = Set(inside.map(\.risk) + [finding.actions.first?.risk ?? .careful])
        return risks.contains(.risky) ? .risky : risks.contains(.careful) ? .careful : .safe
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
