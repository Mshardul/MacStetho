import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoSettings

/// What the panel under the menu bar icon shows. It only reports: its buttons are the same in every state.
public struct MenuPanelContent: Equatable, Sendable {
    /// How a row is drawn. `none` is a reading with no verdict, or one that is not built yet.
    public enum RowState: Equatable, Sendable {
        case fine, warn, bad, unknown, none
    }

    /// One area and what it reads.
    public struct Row: Equatable, Sendable {
        /// The area's name.
        public let name: String
        /// Its number, or why there is none.
        public let value: String
        /// How it is drawn.
        public let state: RowState

        /// A row.
        public init(name: String, value: String, state: RowState) {
            self.name = name
            self.value = value
            self.state = state
        }
    }

    /// The line under the rows.
    public struct Note: Equatable, Sendable {
        /// The short line.
        public let headline: String
        /// What it means.
        public let detail: String

        /// A line.
        public init(headline: String, detail: String) {
            self.headline = headline
            self.detail = detail
        }
    }

    /// The face that fits the health of the Mac. The icon's dot always follows it.
    public let iconMood: Mood
    /// The doctor's face in the panel, which stays content when the user turned the moods off.
    public let mood: Mood
    /// The heading.
    public let title: String
    /// The line under it.
    public let text: String
    /// Processor, memory, disk, battery and network.
    public let rows: [Row]
    /// What else is worth saying.
    public let note: Note?
    /// How far a checkup has got, or nil when none is running.
    public let progress: Double?

    /// A panel from its parts, for drawing it from made-up data.
    public init(
        iconMood: Mood, mood: Mood, title: String, text: String, rows: [Row], note: Note?, progress: Double? = nil
    ) {
        self.iconMood = iconMood
        self.mood = mood
        self.title = title
        self.text = text
        self.rows = rows
        self.note = note
        self.progress = progress
    }

    /// Whether the icon carries a dot: only when something is wrong or could not be checked.
    public var showsDot: Bool {
        iconMood == .worried || iconMood == .pleading || iconMood == .puzzled
    }

    /// Whether *Run checkup* can be pressed.
    public var canRunCheckup: Bool {
        progress == nil
    }
}

/// Everything the panel is worked out from.
struct PanelFacts {
    var light: LightSample?
    var problems: [Problem] = []
    var now: Date
    var checkedAt: Date?
    var diskLimits: DiskSpaceLimits = .default
    var choices = BackgroundChoices()
    var login = LoginState.off
    var permission = AlertPermission.notAsked
    var context = CollectorContext()
    var windowOpen = false
    var progress: Double?
    var moodFollows = true
    var sleepHold = false
    var batteryWorn = false
    var batteryFailed = false
    var leftoverNetwork = false
    var networkFailed = false
}

extension MenuPanelContent {
    init(_ facts: PanelFacts) {
        let rows = Self.rows(facts)
        let states = rows.prefix(3).map(\.state).map(Self.partState)
        iconMood = Mood.following(states)
        mood = iconMood.shown(following: facts.moodFollows)
        let heading = Self.heading(facts, rows)
        title = heading.title
        text = heading.text
        self.rows = rows
        note = Self.note(facts, rows)
        progress = facts.progress
    }

    private static func partState(_ state: RowState) -> PartState {
        switch state {
        case .fine, .none: .healthy
        case .warn: .strained
        case .bad: .critical
        case .unknown: .couldNotCheck
        }
    }

    private static func rows(_ facts: PanelFacts) -> [Row] {
        let light = facts.light
        let stuck = facts.problems.contains { $0.kind == .stuckApp }
        let processor: Row
        if let percent = light?.wholeMacPercent {
            processor = Row(name: "Processor", value: Format.percent(percent), state: stuck ? .bad : .fine)
        } else {
            processor = Row(name: "Processor", value: unread(light), state: light == nil ? .none : .unknown)
        }
        return [processor, memory(light), disk(light, facts.diskLimits), battery(light, facts), network(light, facts)]
    }

    private static func network(_ light: LightSample?, _ facts: PanelFacts) -> Row {
        let failedRow = Row(name: "Network", value: "Could not check", state: .unknown)
        guard let light else {
            return facts.networkFailed ? failedRow : Row(name: "Network", value: "Not read yet", state: .none)
        }
        if light.networkReceivedBytes == nil, light.networkReceiveRate == nil { return failedRow }
        guard let rate = light.networkReceiveRate else {
            return facts.networkFailed ? failedRow : Row(name: "Network", value: "Not read yet", state: .none)
        }
        return Row(
            name: "Network", value: NetworkWords.downRate(rate), state: facts.leftoverNetwork ? .warn : .fine)
    }

    private static func unread(_ light: LightSample?) -> String {
        light == nil ? "Not read yet" : "Could not check"
    }

    private static func notBuilt(_ name: String) -> Row {
        Row(name: name, value: "Not built yet", state: .none)
    }

    private static func battery(_ light: LightSample?, _ facts: PanelFacts) -> Row {
        if facts.sleepHold {
            let value = light?.batteryPercent.map { Format.percent($0) } ?? "Could not check"
            return Row(name: "Battery", value: value, state: .warn)
        }
        guard let light else { return Row(name: "Battery", value: "Not read yet", state: .none) }
        if light.onBattery == false, light.batteryPercent == nil {
            return Row(name: "Battery", value: "No battery", state: .fine)
        }
        guard let percent = light.batteryPercent else {
            return Row(name: "Battery", value: "Could not check", state: .unknown)
        }
        if facts.batteryFailed {
            return Row(name: "Battery", value: Format.percent(percent), state: .bad)
        }
        let worn = facts.batteryWorn || (light.capacityPercent ?? 100) < 80
        return Row(name: "Battery", value: Format.percent(percent), state: worn ? .warn : .fine)
    }

    private static func memory(_ light: LightSample?) -> Row {
        guard let light, let used = light.memoryUsedBytes, let total = light.memoryTotalBytes else {
            return Row(name: "Memory", value: unread(light), state: light == nil ? .none : .unknown)
        }
        let state: RowState =
            switch light.pressureLevel {
            case 0: .fine
            case 1: .warn
            case 2: .bad
            default: .unknown
            }
        return Row(name: "Memory", value: Format.memoryUsed(used: Double(used), total: Double(total)), state: state)
    }

    private static func disk(_ light: LightSample?, _ limits: DiskSpaceLimits) -> Row {
        guard let light, let free = light.diskFreeBytes, let total = light.diskTotalBytes else {
            return Row(name: "Disk", value: unread(light), state: light == nil ? .none : .unknown)
        }
        let state: RowState =
            switch limits.level(freeBytes: free, totalBytes: total) {
            case .serious: .bad
            case .needsAttention: .warn
            case nil: .fine
            }
        return Row(name: "Disk", value: "\(Format.gigabytes(Double(free), .down)) GB free", state: state)
    }

    private static func heading(_ facts: PanelFacts, _ rows: [Row]) -> (title: String, text: String) {
        if facts.progress != nil { return ("Listening", "You can keep working.") }
        let checked = rows.prefix(3)
        let troubled = checked.filter { $0.state == .warn || $0.state == .bad }
        let unknown = checked.filter { $0.state == .unknown }
        let age = (facts.light?.takenAt ?? facts.checkedAt).map {
            Format.checkedAgo(seconds: facts.now.timeIntervalSince($0))
        }
        switch (troubled.count, unknown.count) {
        case (0, 0) where age == nil: return ("I have not checked yet", "Run a checkup, or give me a moment.")
        case (0, 0): return ("All is well", age ?? "")
        case (1, _): return ("Your \(troubled[0].name.lowercased()) needs care", age ?? "")
        case (2, _): return ("Two things need care", age ?? "")
        case (let count, _) where count >= 3: return ("Three things hurt", age ?? "")
        case (_, 1): return ("I could not check your \(unknown[0].name.lowercased())", "Everything else looks fine.")
        default: return ("I could not check everything", "I will try again soon.")
        }
    }

    private static func note(_ facts: PanelFacts, _ rows: [Row]) -> Note? {
        if facts.progress != nil { return Note(headline: "Checking your Mac", detail: "") }
        if let serious = facts.problems.first {
            if facts.permission != .allowed {
                return Note(headline: "I could not tell you", detail: "Alerts are off. Open MacStetho to allow them.")
            }
            return problemNote(serious, facts)
        }
        if let troubled = rows.prefix(3).first(where: { $0.state == .warn || $0.state == .bad }) {
            return Note(headline: "\(troubled.name) needs care", detail: "Open MacStetho to see why.")
        }
        if rows.prefix(3).contains(where: { $0.state == .unknown }) { return nil }
        return statusNote(facts)
    }

    private static func problemNote(_ problem: Problem, _ facts: PanelFacts) -> Note {
        switch problem.kind {
        case .diskFull:
            let free = facts.light?.diskFreeBytes.map { "\(Format.gigabytes(Double($0), .down)) GB left." }
            return Note(headline: "Your disk is almost full", detail: free ?? "Saving files may start to fail.")
        case .stuckApp:
            return Note(
                headline: "\(problem.subject ?? "An app") is stuck",
                detail: "It has kept the processor busy for a long time.")
        case .newStartup:
            return Note(
                headline: "Something new starts with your Mac",
                detail: "Open MacStetho to see it.")
        }
    }

    private static func statusNote(_ facts: PanelFacts) -> Note {
        if !facts.choices.monitoring {
            let reason =
                facts.choices.onboarded ? "You chose not to. Turn it on in Settings." : "Open MacStetho to set me up."
            return Note(headline: "Not checking in the background", detail: reason)
        }
        if facts.login == .needsApproval {
            return Note(
                headline: "I will stop when you restart", detail: "macOS is waiting for you to allow me at login.")
        }
        if facts.login == .off {
            return Note(
                headline: "I will stop when you restart",
                detail: "You chose not to start me at login. You can change that in Settings.")
        }
        if facts.context.lowPowerMode {
            return Note(headline: "Checking less often", detail: "Low Power Mode is on, so I save your battery.")
        }
        if !facts.windowOpen {
            return Note(
                headline: "Checking from the menu bar", detail: "I check more often when something seems wrong.")
        }
        return Note(headline: "Nothing needs treating", detail: "I will say if that changes.")
    }
}
