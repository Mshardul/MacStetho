import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import NetworkCheck
import Observation

/// The saved checkups as the window needs them: what is kept, what each checkup adds, and clearing.
@MainActor @Observable
final class HistoryKeeper {
    /// The saved checkups of the last keep days, oldest first.
    private(set) var points: [HistoryPoint] = []
    /// What is kept, and how the history stands.
    private(set) var summary = HistorySummary(state: .ready, pointCount: 0, oldest: nil, bytes: 0)

    /// Whether "Clear history?" is being asked.
    private(set) var isAskingToClear = false

    /// Whether the history was just cleared, until the next checkup or the next move.
    private(set) var justCleared = false

    /// What to say over a chart that cannot be drawn because of how the history stands, if anything.
    var unavailableMessage: String? {
        switch summary.state {
        case .notAvailableNow: "I cannot draw this right now."
        case .pausedUntilCleared: "I am not saving right now."
        default: nil
        }
    }

    @ObservationIgnored private var pending: Task<Void, Never>?
    private let store: any HistoryStoring
    private let now: @Sendable () -> Date
    private let ledger: NetworkLedger?
    private let ledgerFile: (any DayLedgerClearing)?

    init(
        store: any HistoryStoring, now: @escaping @Sendable () -> Date, ledger: NetworkLedger? = nil,
        ledgerFile: (any DayLedgerClearing)? = nil
    ) {
        self.store = store
        self.now = now
        self.ledger = ledger
        self.ledgerFile = ledgerFile
    }

    /// Reads what is kept.
    func read(keepDays: Int) async {
        let since = now().addingTimeInterval(-Double(keepDays) * 86_400)
        points = (try? await store.points(since: since)) ?? []
        summary = await store.summary()
    }

    /// Saves the checkup if the user keeps a history, then adds the trend findings the saved checkups show to
    /// the memory result. A history that fails never stops a checkup.
    func record(_ results: CheckupResults, limits: HistoryLimits, keep: Bool) async -> CheckupResults {
        justCleared = false
        if keep {
            _ = await HistoryRecorder(store: store).record(results, takenAt: now(), limits: limits)
        }
        await read(keepDays: limits.keepDays)
        let findings = TrendReader(limits: limits).findings(in: points, now: now())
        return results.addingFindings(findings, toCheck: "memory")
    }

    /// Lets go of the loaded points while no window needs them. The next `read` loads them again.
    func release() {
        points = []
    }

    /// Asks "Clear history?", or stops asking. Nothing is deleted until `clear`.
    func ask(_ asking: Bool) {
        isAskingToClear = asking
        justCleared = false
    }

    /// Deletes every saved checkup and set-aside file, in the order asked.
    func clear(keepDays: Int) {
        isAskingToClear = false
        let previous = pending
        pending = Task {
            await previous?.value
            let cleared = (try? await store.clear()) != nil
            ledger?.clear()
            try? ledgerFile?.clear()
            await read(keepDays: keepDays)
            justCleared = cleared
        }
    }

    func wait() async {
        await pending?.value
    }
}
