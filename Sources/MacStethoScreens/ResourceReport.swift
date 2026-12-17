import MacStethoCore

/// What the processor or memory check's result means for the home screen.
struct ResourceReport: AreaSummary {
    let part: MapPart
    let title: String
    let speech: Speech

    init(kind: ResourceKind, results: CheckupResults, disabled: Bool, hidden: Set<String>) {
        let outcome = AreaOutcome(
            results: results, checkID: kind.checkID, disabled: disabled, hidden: hidden, whenMissing: .notBuilt)
        switch outcome {
        case .switchedOff:
            self = Self.switchedOff(kind)
        case .notBuilt:
            self = ResourceReport(kind, .notBuilt, "", "Not built yet", Self.said("", ""))
        case .checked(let shown, let readings):
            self = Self.checked(kind, shown: shown, readings: readings)
        case .ignored(let level, let readings):
            self = Self.ignored(kind, level: level, readings: readings)
        case .couldNotCheck(let reason):
            self = Self.couldNotCheck(kind, reason)
        }
    }

    private init(_ kind: ResourceKind, _ state: PartState, _ value: String, _ title: String, _ speech: Speech) {
        part = MapPart(area: kind.area, state: state, value: value, offersAccess: false)
        self.title = title
        self.speech = speech
    }

    private init(part: MapPart, title: String, speech: Speech) {
        self.part = part
        self.title = title
        self.speech = speech
    }

    private static func said(_ headline: String, _ body: String) -> Speech {
        Speech(headline: headline, body: body)
    }

    private static func switchedOff(_ kind: ResourceKind) -> ResourceReport {
        ResourceReport(
            kind, .switchedOff, "", "Nothing was checked",
            said("There is nothing to look at.", "The \(kind.noun) check is switched off in your settings file."))
    }

    /// The number shown under the area's name.
    private static func value(_ kind: ResourceKind, _ readings: [Metric]) -> String {
        func reading(_ name: String) -> Double? { readings.first { $0.name == name }?.value }
        switch kind {
        case .processor:
            return reading("wholeMacPercent").map { "\(Format.percent($0)) in use" } ?? ""
        case .memory:
            guard let used = reading("usedBytes"), let total = reading("totalBytes") else { return "" }
            return Format.memoryUsed(used: used, total: total)
        }
    }

    private static func checked(_ kind: ResourceKind, shown: [Finding], readings: [Metric]) -> ResourceReport {
        let value = value(kind, readings)
        guard let top = shown.reduce(nil, { Self.more($0, $1) }) else {
            let fine =
                kind == .processor
                ? "Nothing stayed high in my checks." : "Your Mac has enough memory for what is open."
            return ResourceReport(
                kind, .healthy, value, "Your \(kind.noun) is in good health",
                said("Your \(kind.noun) looks fine.", fine))
        }
        let state = top.level == .serious ? PartState.critical : .strained
        return ResourceReport(kind, state, value, "Your \(kind.noun) needs care", speech(kind, for: top))
    }

    /// The more serious of two findings. The first wins a tie, so the busiest stays first.
    private static func more(_ best: Finding?, _ next: Finding) -> Finding {
        guard let best else { return next }
        return next.level > best.level ? next : best
    }

    private static func speech(_ kind: ResourceKind, for finding: Finding) -> Speech {
        if kind == .processor { return processorSpeech(finding) }
        if finding.id.hasPrefix("memory.devServer.") {
            return said(
                "A development server has been running a long time.", "Nothing here shows whether anything uses it.")
        }
        return said(finding.title + ".", finding.explanation)
    }

    private static func processorSpeech(_ finding: Finding) -> Speech {
        if finding.level == .serious {
            return said("A left-over helper is stuck on your processor.", "That drains the battery and warms the Mac.")
        }
        if finding.id.hasPrefix("processor.leftover.") {
            return said("A helper was left behind and is still busy.", "That drains the battery.")
        }
        return said("Something is stuck on your processor.", "That drains the battery and warms the Mac.")
    }

    private static func ignored(_ kind: ResourceKind, level: Level, readings: [Metric]) -> ResourceReport {
        let headline =
            level == .serious ? "Your \(kind.noun) has a serious warning." : "Your \(kind.noun) has a warning."
        return ResourceReport(
            kind, .ignored, value(kind, readings), "\(kind.noun.capitalized) warning ignored",
            said(headline, "You asked me to leave it alone."))
    }

    private static func couldNotCheck(_ kind: ResourceKind, _ reason: CouldNotCheckReason) -> ResourceReport {
        let refused = reason == .permissionDenied
        let body = "Try again. Nothing was changed."
        let title = "I could not check your \(kind.noun)"
        return ResourceReport(
            part: MapPart(
                area: kind.area, state: .couldNotCheck, value: refused ? "Not allowed" : "Not read",
                offersAccess: false),
            title: title, speech: said("\(title).", body))
    }
}
