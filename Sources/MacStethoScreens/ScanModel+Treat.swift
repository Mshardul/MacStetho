import MacStethoCore

/// What the Prescription page's commands do.
extension ScanModel {
    /// Does the command if it is one of the Prescription page's. Returns whether it was.
    func handleTreat(_ command: Command) -> Bool {
        switch command {
        case .togglePick(let id): treatment.toggle(id, pickable: Set(pickable.map(\.id)))
        case .selectAllSafe: treatment.selectAllSafe(safeFindings)
        case .review: treatment.review(pickableItems, ignored: ignoredIDs)
        case .cancelReview: treatment.cancelReview()
        case .setSecondConfirmed(let sure): treatment.setSecondConfirmed(sure)
        default: return handleTreatment(command)
        }
        return true
    }

    /// Waits until no treatment is running. For tests.
    public func waitForTreatment() async {
        await treatment.wait()
    }

    /// Waits until "Stop after this item" has reached the treatment. For tests.
    public func waitForStopRequest() async {
        await treatment.waitForStop()
    }

    /// The commands of a treatment that was agreed to: run it, stop it, and what follows.
    private func handleTreatment(_ command: Command) -> Bool {
        switch command {
        case .confirmTreat: treatment.confirm(pickableItems, ignored: ignoredIDs)
        case .stopTreating: treatment.stop()
        case .finishTreat: treatment.finish()
        case .retryTreat:
            // "Try again" while the ignore list cannot be read reads it again first.
            if ignored.state != .ready { ignored.load() }
            treatment.retry(pickableItems, ignored: ignoredIDs)
        case .showTreatDetails, .closeTreatDetails: treatment.showDetails(command == .showTreatDetails)
        default: return false
        }
        return true
    }

    /// The findings shown on the page that hold items a cleanup can remove. A finding on the ignore list at any
    /// level is left out, because its items are never removed.
    private var pickable: [Finding] {
        let items = lastRun?.cleanupItems ?? []
        let entries = ignoredIDs
        return (lastRun?.findings ?? []).filter {
            !ignored.hides($0) && TreatContent.risk(of: $0, items: items, ignored: entries) != nil
        }
    }

    /// The pickable findings whose action and every item are Safe, by the same rule as the page's badge.
    /// Careful and Risky ones are never picked for the user.
    private var safeFindings: Set<String> {
        let items = pickableItems
        let entries = ignoredIDs
        return Set(pickable.filter { TreatContent.risk(of: $0, items: items, ignored: entries) == .safe }.map(\.id))
    }

    /// The items of the pickable findings.
    private var pickableItems: [CleanupItem] {
        let ids = Set(pickable.map(\.id))
        return (lastRun?.cleanupItems ?? []).filter { ids.contains($0.findingID) }
    }

    /// Every finding on the ignore list as it is now, at any level. Their items are never removed.
    private var ignoredIDs: Set<String> {
        Set(ignored.entries.map(\.id))
    }
}
