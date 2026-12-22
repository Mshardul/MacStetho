import Foundation
import MacStethoCore

/// The last checkup that ran, kept so every page can be worked out again from it.
struct CheckupRun: Sendable {
    let results: CheckupResults
    let checks: [any Check]
    let disabled: Set<String>
    /// When the checks ran, or nil if none did.
    let checkedAt: Date?

    var findings: [Finding] {
        results.results.flatMap(Self.findings)
    }

    /// The finding with this id and the check that found it.
    func find(_ id: String) -> (finding: Finding, checkID: String)? {
        for result in results.results {
            if let finding = Self.findings(result).first(where: { $0.id == id }) {
                return (finding, result.checkID)
            }
        }
        return nil
    }

    /// The result of the check with this id, if it ran.
    func result(for checkID: String) -> CheckResult? {
        results.results.first { $0.checkID == checkID }
    }

    @MainActor
    func home(_ list: IgnoreList, sleepFindings: [Finding] = [], leftoverFindings: [Finding] = []) -> HomeContent {
        HomeContent(
            results: results,
            hidden: Set(findings.filter(list.hides).map(\.id)), disabled: disabled,
            sleepFindings: sleepFindings, leftoverFindings: leftoverFindings)
    }

    @MainActor
    func report(machine: Machine?, list: IgnoreList, app: AppCost? = nil, sleepHolds: Int = 0) -> String {
        let ignored = list.state == .ready ? findings.count(where: list.hides) : nil
        return HealthReport.text(
            HealthReport.Input(
                results: results, checks: checks, disabled: disabled, checkedAt: checkedAt,
                machine: machine, ignored: ignored, app: app, sleepHolds: sleepHolds))
    }

    private static func findings(_ result: CheckResult) -> [Finding] {
        if case .checked(let findings) = result.outcome { findings } else { [] }
    }
}
