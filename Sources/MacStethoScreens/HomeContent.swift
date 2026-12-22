import MacStethoCore

/// The doctor's face.
public enum Mood: String, CaseIterable, Sendable {
    case content, worried, pleading, puzzled, overjoyed, attentive

    /// The face that fits the health of the areas.
    public static func following(_ states: [PartState]) -> Mood {
        let troubled = states.count { $0 == .strained || $0 == .critical }
        if troubled == 0 { return states.contains(.couldNotCheck) ? .puzzled : .content }
        return troubled <= 2 ? .worried : .pleading
    }

    /// The face to show. Without `following`, only the faces for actions replace the content one.
    public func shown(following: Bool) -> Mood {
        following || self == .overjoyed || self == .attentive ? self : .content
    }
}

/// How one area of the Mac is drawn.
public enum PartState: CaseIterable, Equatable, Sendable {
    case healthy, strained, critical, couldNotCheck, notBuilt, switchedOff, ignored

    /// The words under the area's name.
    public var label: String {
        switch self {
        case .healthy: "Healthy"
        case .strained: "Strained"
        case .critical: "Critical"
        case .couldNotCheck: "Could not check"
        case .notBuilt: "Not built yet"
        case .switchedOff: "Switched off"
        case .ignored: "Ignored"
        }
    }
}

/// One area on the picture of the Mac.
public struct MapPart: Equatable, Sendable {
    /// Which area.
    public let area: Area
    /// How it is drawn.
    public let state: PartState
    /// Its number, or why there is none. Empty when there is nothing to say.
    public let value: String
    /// Whether to offer the button that opens the permission settings.
    public let offersAccess: Bool

    /// One area of the picture.
    public init(area: Area, state: PartState, value: String, offersAccess: Bool) {
        self.area = area
        self.state = state
        self.value = value
        self.offersAccess = offersAccess
    }
}

/// What the doctor says.
public struct Speech: Equatable, Sendable {
    /// The short line.
    public let headline: String
    /// The rest.
    public let body: String

    /// What the doctor says.
    public init(headline: String, body: String) {
        self.headline = headline
        self.body = body
    }
}

/// What the home screen shows after a checkup.
public struct HomeContent: Equatable, Sendable {
    /// The window's title.
    public let title: String
    /// What the doctor says.
    public let speech: Speech
    /// Processor, memory, disk and battery, in that order.
    public let parts: [MapPart]
    /// The doctor's face.
    public let mood: Mood

    /// Home from its parts.
    public init(title: String, speech: Speech, parts: [MapPart], mood: Mood) {
        self.title = title
        self.speech = speech
        self.parts = parts
        self.mood = mood
    }

    /// The same home, with the face that fits the choice about moods.
    func faced(following: Bool) -> HomeContent {
        HomeContent(title: title, speech: speech, parts: parts, mood: mood.shown(following: following))
    }

    /// Home for the results of a checkup. `disabled` (ids of switched-off checks) tells a switched-off
    /// check from a missing one, and `hidden` holds the ids of ignored findings.
    public init(
        results: CheckupResults, hidden: Set<String> = [], disabled: Set<String> = [],
        sleepFindings: [Finding] = [], leftoverFindings: [Finding] = []
    ) {
        let processor = ResourceReport(
            kind: .processor, results: results, disabled: disabled.contains("processor"), hidden: hidden)
        let memory = ResourceReport(
            kind: .memory, results: results, disabled: disabled.contains("memory"), hidden: hidden)
        let others = [processor, memory].contains { ![.notBuilt, .switchedOff].contains($0.part.state) }
        let disk = DiskReport(
            results: results, disabled: disabled.contains("diskSpace"), hidden: hidden,
            alone: !others)
        let battery = BatteryReport(
            results: results, disabled: disabled.contains("battery"), hidden: hidden, sleep: sleepFindings)
        let reports: [any AreaSummary] = [processor, memory, disk, battery]
        let parts = reports.map(\.part)
        let said = Self.mostSerious(of: reports)
        let network = Self.networkState(
            results: results, hidden: hidden, disabled: disabled.contains("network"), leftover: leftoverFindings)
        self.init(
            title: said.title, speech: said.speech, parts: parts,
            mood: .following(parts.map(\.state) + [network]))
    }

    /// Network is not on the picture. A leftover download still strains the mood, and a failed read puzzles it.
    private static func networkState(
        results: CheckupResults, hidden: Set<String>, disabled: Bool, leftover: [Finding]
    ) -> PartState {
        if disabled { return .switchedOff }
        let outcome = AreaOutcome(
            results: results, checkID: "network", disabled: false, hidden: hidden, whenMissing: .notBuilt)
        let extra = leftover.filter { !hidden.contains($0.id) }
        switch outcome {
        case .couldNotCheck: return .couldNotCheck
        case .checked(let shown, _):
            return shown.isEmpty && extra.isEmpty ? .healthy : .strained
        case .ignored:
            return extra.isEmpty ? .ignored : .strained
        default:
            return extra.isEmpty ? .notBuilt : .strained
        }
    }

    /// The title and speech of the area in the worst state. Several areas in the same good or switched-off
    /// state are spoken of together.
    private static func mostSerious(of reports: [any AreaSummary]) -> (title: String, speech: Speech) {
        var worst = reports[0]
        for report in reports where rank(report.part.state) > rank(worst.part.state) { worst = report }
        let same = reports.filter { $0.part.state == worst.part.state }
        guard same.count > 1 else { return (worst.title, worst.speech) }
        switch worst.part.state {
        case .healthy:
            let names = list(same.map { $0.part.area.rawValue })
            return (
                "Your Mac is in good health",
                Speech(headline: "Everything I checked looks fine.", body: "I checked your \(names).")
            )
        case .switchedOff:
            return (
                "Nothing was checked",
                Speech(
                    headline: "There is nothing to look at.",
                    body: "The checks are switched off in your settings file.")
            )
        default:
            return (worst.title, worst.speech)
        }
    }

    private static func rank(_ state: PartState) -> Int {
        switch state {
        case .critical: 6
        case .strained: 5
        case .couldNotCheck: 4
        case .ignored: 3
        case .healthy: 2
        case .switchedOff: 1
        case .notBuilt: 0
        }
    }

    private static func list(_ names: [String]) -> String {
        guard let last = names.last, names.count > 1 else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + " and " + last
    }
}
