import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings

/// Builds the Network page from the last checkup, the day ledger and the live reads.
struct NetworkPageInput {
    var run: CheckupRun?
    var keeper: NetworkKeeper
    var leftoverFindings: [Finding]
    var limits: NetworkLimits
    var history: [HistoryPoint]
    var historyLimits: HistoryLimits
    var now: Date
    var hidden: Set<String>
    var monitoring: Bool
    var checking: Bool
}

@MainActor
enum NetworkContent {
    static func page(_ input: NetworkPageInput) -> NetworkPageContent {
        if input.checking { return checking(input) }
        let health = input.run?.result(for: "network")
        let failed = healthFailed(health)
        let checked = isChecked(health)
        let ledger = input.keeper.ledger.snapshot
        let incomplete = ledger.isIncomplete(at: input.now) || !input.monitoring
        let findings = shownFindings(health, leftover: input.leftoverFindings, hidden: input.hidden)
        let rows = rows(ledger: ledger, keeper: input.keeper, findings: findings)
        let graph = TrendGraph.network(points: input.history, limits: input.historyLimits)
        return NetworkPageContent(
            state: .ready, title: title(input, failed: failed != nil),
            subtitle: subtitle(ledger: ledger, incomplete: incomplete, failed: failed != nil), graph: graph,
            listHeading: NetworkWords.heading, rows: rows,
            emptyMessage: emptyMessage(rows: rows, failed: failed, keeper: input.keeper),
            advice: advice(input, checked: checked, failed: failed),
            selected: input.keeper.picked, detail: detail(input, ledger: ledger, findings: findings),
            mood: mood(checked: checked, failed: failed != nil, findings: findings),
            needsCheck: !checked && failed == nil, showsReadAgain: input.keeper.ready, failed: failed != nil)
    }

    private static func checking(_ input: NetworkPageInput) -> NetworkPageContent {
        NetworkPageContent(
            state: .checking, title: "Network", subtitle: "You can keep working.",
            graph: TrendGraph.network(points: input.history, limits: input.historyLimits),
            listHeading: NetworkWords.heading, rows: [], emptyMessage: nil,
            advice: ResourcePageContent.Advice(
                title: "I am looking", text: "I am checking the network with the rest of your Mac."),
            selected: nil, detail: nil, mood: .content, needsCheck: false, showsReadAgain: false, failed: false)
    }

    private static func title(_ input: NetworkPageInput, failed: Bool) -> String {
        NetworkWords.title(
            receive: input.keeper.receiveRate, send: input.keeper.sendRate, failed: failed || input.keeper.liveFailed)
    }

    private static func subtitle(ledger: DayLedger, incomplete: Bool, failed: Bool) -> String {
        let today = ledger.wholeMacToday.map { $0.receivedBytes + $0.sentBytes }
        return NetworkWords.subtitle(today: today, incomplete: incomplete && !failed, failed: failed)
    }

    private static func isChecked(_ result: CheckResult?) -> Bool {
        if case .checked = result?.outcome { return true }
        return false
    }

    private static func healthFailed(_ result: CheckResult?) -> CouldNotCheckReason? {
        if case .couldNotCheck(let reason) = result?.outcome { return reason }
        return nil
    }

    static func shownFindings(_ result: CheckResult?, leftover: [Finding], hidden: Set<String>) -> [Finding] {
        var list: [Finding] = []
        if case .checked(let findings) = result?.outcome { list += findings }
        list += leftover
        var seen: Set<String> = []
        return list.filter { finding in
            guard finding.id.hasPrefix("network.leftover."), !hidden.contains(finding.id) else { return false }
            return seen.insert(finding.id).inserted
        }
    }

    private static func mood(checked: Bool, failed: Bool, findings: [Finding]) -> Mood {
        if failed { return .puzzled }
        if !findings.isEmpty { return .worried }
        return checked ? .content : .content
    }
}
