import MacStethoCore

/// What the battery check's result means for the home screen.
struct BatteryReport: AreaSummary {
    let part: MapPart
    let title: String
    let speech: Speech

    init(results: CheckupResults, disabled: Bool, hidden: Set<String>, sleep: [Finding]) {
        let outcome = AreaOutcome(
            results: results, checkID: "battery", disabled: disabled, hidden: hidden, whenMissing: .notBuilt)
        switch outcome {
        case .switchedOff:
            self = Self.make(.switchedOff, "", "Nothing was checked", "The battery check is switched off.")
        case .notBuilt:
            self = Self.make(.notBuilt, "", "Not built yet", "")
        case .couldNotCheck:
            self = Self.make(.couldNotCheck, "Could not check", "I could not check the battery", "Try again.")
        case .checked(let shown, let readings):
            self = Self.from(readings: readings, findings: shown + sleep.filter { !hidden.contains($0.id) })
        case .ignored(_, let readings):
            self = Self.from(readings: readings, findings: sleep.filter { !hidden.contains($0.id) })
        }
    }

    private init(part: MapPart, title: String, speech: Speech) {
        self.part = part
        self.title = title
        self.speech = speech
    }

    private static func make(_ state: PartState, _ value: String, _ title: String, _ body: String) -> BatteryReport {
        BatteryReport(
            part: MapPart(area: .battery, state: state, value: value, offersAccess: false), title: title,
            speech: Speech(headline: title, body: body))
    }

    private static func from(readings: [Metric], findings: [Finding]) -> BatteryReport {
        let hasBattery = readings.first { $0.name == "hasBattery" }?.value != 0
        if !hasBattery {
            if findings.contains(where: { $0.id.hasPrefix("battery.sleep.") }) {
                return make(
                    .strained, "No battery", "Something is keeping your Mac awake", findings[0].explanation)
            }
            return make(.healthy, "No battery", "This Mac has no battery", "I can still look at energy and devices.")
        }
        let capacity = readings.first { $0.name == "capacityPercent" }?.value
        let value = capacity.map { "\(Int($0))% capacity" } ?? ""
        if findings.contains(where: { $0.id == "battery.failure" }) {
            return make(.critical, "Service recommended", "Your battery needs care", "macOS reports a failure.")
        }
        if findings.contains(where: { $0.level >= .needsAttention }) {
            let worn = findings.contains { $0.id == "battery.worn" }
            let title = worn ? "Your battery needs care" : "Something is keeping your Mac awake"
            return make(.strained, worn ? "Service recommended" : value, title, findings[0].explanation)
        }
        return make(.healthy, value, "Your battery looks fine", "It holds what it should.")
    }
}
