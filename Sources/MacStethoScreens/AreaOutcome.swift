import MacStethoCore

/// What one check's result means for the home map, before any words are chosen.
enum AreaOutcome {
    /// The check is switched off in the settings file.
    case switchedOff
    /// No check of this area was part of the checkup.
    case notBuilt
    /// It ran. These are the findings that are not ignored, possibly none.
    case checked(shown: [Finding], readings: [Metric])
    /// It ran and found something, but every finding is ignored.
    case ignored(level: Level, readings: [Metric])
    /// It could not run.
    case couldNotCheck(CouldNotCheckReason)

    /// The outcome of the check `checkID`. `whenMissing` says what no result at all means.
    init(
        results: CheckupResults, checkID: String, disabled: Bool, hidden: Set<String>, whenMissing: AreaOutcome
    ) {
        if disabled {
            self = .switchedOff
            return
        }
        guard let result = results.results.first(where: { $0.checkID == checkID }) else {
            self = whenMissing
            return
        }
        switch result.outcome {
        case .checked(let findings):
            let shown = findings.filter { !hidden.contains($0.id) }
            if shown.isEmpty, let level = findings.map(\.level).max() {
                self = .ignored(level: level, readings: result.readings)
            } else {
                self = .checked(shown: shown, readings: result.readings)
            }
        case .couldNotCheck(let reason):
            self = .couldNotCheck(reason)
        }
    }

    /// The most serious level among the findings that are shown.
    var level: Level? {
        if case .checked(let shown, _) = self { shown.map(\.level).max() } else { nil }
    }
}

/// How an area is drawn on the home map and what it says there.
protocol AreaSummary {
    var part: MapPart { get }
    var title: String { get }
    var speech: Speech { get }
}
