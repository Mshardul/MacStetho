import MacStethoCore
import MacStethoTreatment

extension CheckupRun {
    /// What the Developer leftovers check found it could remove. Never saved.
    var cleanupItems: [CleanupItem] {
        result(for: "developerLeftovers")?.cleanup ?? []
    }

    /// The free space the disk check read, if it ran.
    var freeBytes: Int64? {
        let reading = result(for: "diskSpace")?.readings.first { $0.name == "freeBytes" }
        return reading.map { Int64($0.value) }
    }
}

/// The words of each Prescription step, worked out from the keeper's ids and sizes.
extension TreatContent {
    /// The window's title on the Prescription page.
    public var title: String {
        switch step {
        case .treating: TreatWords.treatingTitle
        case .done(let done): done.isPartial ? TreatWords.partlyTitle : TreatWords.doneTitle
        default: TreatWords.pageTitle
        }
    }

    /// The line under the title.
    public var subtitle: String {
        switch step {
        case .picking where afterTreatment != nil: TreatWords.treatedSubtitle
        case .picking, .confirming: total == nil ? TreatWords.listSubtitle : TreatWords.pickingSubtitle
        case .treating: TreatWords.treatingSubtitle
        case .done(let done): done.recorded ? TreatWords.recorded : TreatWords.notAllRecorded
        case .refused: TreatWords.nothingChanged
        }
    }

    /// What the page says when a treatment was refused, or nil.
    public var refusedWords: (title: String, text: String)? {
        guard case .refused(let refusal) = step else { return nil }
        return TreatWords.refused(listUnreadable: refusal == .ignoreListUnreadable)
    }

    /// Whether the refusal offers "Start a new list", because the ignore list cannot be read.
    public var canStartNewList: Bool {
        step == .refused(.ignoreListUnreadable)
    }

    /// The total box, when any finding can be treated here. "Review and treat" is on only when `open` (the ignore
    /// list is read and the list is not from before the last treatment) and something is picked.
    static func total(_ items: [TreatItem], free: Int64?, open: Bool) -> TreatTotal? {
        guard items.contains(where: { $0.risk != nil }) else { return nil }
        let picked = items.filter(\.picked)
        let bytes = picked.reduce(Int64(0)) { $0 + $1.bytes }
        let risky = picked.contains { $0.risk == .risky }
        let careful = picked.contains { $0.risk == .careful }
        return TreatTotal(
            label: risky ? TreatWords.riskyLabel : careful ? TreatWords.carefulLabel : TreatWords.freeLabel,
            warns: risky, freeNow: free.map(TreatWords.wholeSize),
            freeAfter: picked.isEmpty ? nil : free.map { TreatWords.size($0 + bytes) }, picked: TreatWords.size(bytes),
            canReview: open && !picked.isEmpty)
    }

    /// The items inside the chosen finding, by name and size.
    static func lines(in finding: String?, _ cleanup: [CleanupItem]) -> [TreatLine] {
        cleanup.filter { $0.findingID == finding }.map { TreatLine(name: $0.name, value: TreatWords.size($0.bytes)) }
    }

    @MainActor
    static func step(_ keeper: TreatKeeper, titles: [String: String], free: Int64?) -> Step {
        switch keeper.phase {
        case .picking: .picking
        case .confirming(let plan): .confirming(confirm(plan, titles: titles, sure: keeper.secondConfirmed))
        case .treating(let plan, let done, let stopping): .treating(progress(plan, done: done, stopping: stopping))
        case .finished(let plan, let result): .done(done(plan, result, free: free))
        case .refused(let refusal, _): .refused(refusal)
        }
    }

    /// The consent dialog. Deleted items are listed by finding; items for the Trash one by one, by name.
    private static func confirm(_ plan: TreatmentPlan, titles: [String: String], sure: Bool) -> TreatConfirm {
        let deleting = plan.items.filter { $0.method == .delete }
        let trashing = plan.items.filter { $0.method == .trash }
        var findings: [String] = []
        for item in deleting where !findings.contains(item.findingID) { findings.append(item.findingID) }
        let lines =
            findings.map { id in
                let inside = deleting.filter { $0.findingID == id }
                let name = titles[id] ?? inside.first?.name ?? ""
                return TreatLine(name: name, value: TreatWords.size(inside.reduce(Int64(0)) { $0 + $1.bytes }))
            } + trashing.map { TreatLine(name: $0.name, value: TreatWords.size($0.bytes)) }
        let second = plan.confirmation == .second ? TreatWords.riskyQuestion : nil
        // Said as folders only when every one is a build folder with no marker; a linked cache is an item.
        let folders = trashing.allSatisfy { $0.findingID == unmarkedBuildFolders }
        if trashing.isEmpty {
            return TreatConfirm(
                title: TreatWords.deleteTitle(findings.count, plan.totalBytes), text: TreatWords.deleteText,
                lines: lines, confirm: TreatWords.deleteButton(findings.count), cancel: TreatWords.notNow,
                mood: .overjoyed, second: second, secondConfirmed: sure)
        }
        if deleting.isEmpty {
            return TreatConfirm(
                title: TreatWords.trashTitle(trashing.count, folders: folders),
                text: TreatWords.trashText(folders: folders), lines: lines, confirm: TreatWords.moveToTrash,
                cancel: TreatWords.keepThem, mood: .attentive, second: second, secondConfirmed: sure)
        }
        return TreatConfirm(
            title: TreatWords.mixedTitle(deleting: findings.count, trashing: trashing.count, folders: folders),
            text: TreatWords.mixedText(folders: folders), lines: lines, confirm: TreatWords.deleteAndMove,
            cancel: TreatWords.notNow, mood: .attentive, second: second, secondConfirmed: sure)
    }

    /// The finding of build folders with no project marker beside them.
    private static let unmarkedBuildFolders = "developer.build.other"

    private static func progress(_ plan: TreatmentPlan, done: Int, stopping: Bool) -> TreatProgressWords {
        let items = unique(plan.items)
        let total = max(items.count, 1)
        let current = items.indices.contains(done) ? items[done].name : items.last?.name ?? ""
        return TreatProgressWords(
            title: TreatWords.clearing(current),
            text: stopping ? TreatWords.stopping : TreatWords.progress(min(done + 1, total), of: total),
            fraction: Double(done) / Double(total), stopping: stopping)
    }

    /// The result. Only deleted space is freed; space in the Trash waits there.
    private static func done(_ plan: TreatmentPlan, _ result: TreatmentResult, free: Int64?) -> TreatDone {
        let items = unique(plan.items)
        let names = Dictionary(items.map { ($0.id, $0.name) }) { first, _ in first }
        let finished = Set(result.removed + result.alreadyGone)
        let partial = !result.failed.isEmpty || result.stoppedEarly || result.recordStopped
        let money = TreatWords.money(freed: result.freedBytes, trashed: result.movedToTrashBytes)
        let said: [String?]
        if partial {
            let failed = result.failed.compactMap { names[$0] }
            said = [
                money, failed.isEmpty ? nil : TreatWords.failed(failed),
                result.recordStopped ? TreatWords.recordStopped : result.stoppedEarly ? TreatWords.youStopped : nil,
                result.unrecorded.flatMap { names[$0] }.map(TreatWords.unrecorded),
            ]
        } else {
            said = [
                money == nil ? TreatWords.allGone : nil, free.map { TreatWords.nowFree($0 + result.freedBytes) },
                result.movedToTrashBytes > 0 ? TreatWords.getTheRest : nil,
            ]
        }
        return TreatDone(
            isPartial: partial,
            headline: partial ? TreatWords.treated(finished.count, of: items.count) : money ?? TreatWords.nothingNeeded,
            text: said.compactMap { $0 }.joined(separator: " "), mood: partial ? .worried : .overjoyed,
            recorded: !result.recordStopped, canRetry: items.contains { !finished.contains($0.id) },
            details: items.map { TreatLine(name: $0.name, value: status($0, result)) },
            detailsText: result.recordStopped ? TreatWords.detailsNotAll : TreatWords.detailsRecorded)
    }

    private static func status(_ item: CleanupItem, _ result: TreatmentResult) -> String {
        if result.removed.contains(item.id) {
            let how = item.method == .delete ? TreatWords.deleted : TreatWords.movedToTrash
            return result.unrecorded == item.id ? how + TreatWords.notInRecord : how
        }
        if result.alreadyGone.contains(item.id) { return TreatWords.alreadyGone }
        return result.failed.contains(item.id) ? TreatWords.notRemoved : TreatWords.notTouched
    }

    /// Each item once, in plan order, as the treater takes them.
    private static func unique(_ items: [CleanupItem]) -> [CleanupItem] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }
}
