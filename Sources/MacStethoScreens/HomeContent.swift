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

    /// Home for the results of a checkup. `diskDisabled` tells a switched-off check from a missing one,
    /// and `hidden` holds the ids of ignored findings.
    public init(results: CheckupResults, diskDisabled: Bool, hidden: Set<String> = []) {
        let disk = DiskReport(results: results, disabled: diskDisabled, hidden: hidden)
        let parts = [Area.processor, .memory, .disk, .battery].map { area in
            area == .disk ? disk.part : MapPart(area: area, state: .notBuilt, value: "", offersAccess: false)
        }
        self.init(title: disk.title, speech: disk.speech, parts: parts, mood: .following(parts.map(\.state)))
    }
}
