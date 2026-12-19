import MacStethoCore

extension CheckupResults {
    /// The same results with more findings on one check's result. Nothing changes if that check did not run
    /// or could not check, so a trend never makes a check look as if it ran.
    func addingFindings(_ extra: [Finding], toCheck id: String) -> CheckupResults {
        guard !extra.isEmpty else { return self }
        return CheckupResults(
            results: results.map { result in
                guard result.checkID == id, case .checked(let found) = result.outcome else { return result }
                return CheckResult(
                    checkID: result.checkID, area: result.area, outcome: .checked(found + extra),
                    readings: result.readings, report: result.report, details: result.details)
            })
    }
}
