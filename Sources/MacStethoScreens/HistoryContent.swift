import Foundation
import MacStethoHistory
import MacStethoSettings

/// What the Record page shows on its History tab. The doctor speaks in the right panel, never in the main one.
public struct HistoryContent: Equatable, Sendable {
    /// How the tab stands.
    public enum State: Equatable, Sendable {
        case nothingSaved, saved, off, notAvailableNow, olderSetAside, pausedUntilCleared, savingStopped
        case askingToClear, cleared
    }

    /// One saved checkup in the list.
    public struct Row: Equatable, Identifiable, Sendable {
        /// Identity of the row.
        public let id: String
        /// When it ran, as "Today, 00:06".
        public let time: String
        /// One line of its numbers.
        public let summary: String

        /// A row.
        public init(id: String, time: String, summary: String) {
            self.id = id
            self.time = time
            self.summary = summary
        }
    }

    /// The question asked before everything is deleted.
    public struct Confirmation: Equatable, Sendable {
        /// The question.
        public let title: String
        /// Says exactly what is deleted.
        public let text: String
        /// The button that deletes.
        public let confirm: String
        /// The button that keeps the history.
        public let cancel: String

        /// A question from its parts.
        public init(title: String, text: String, confirm: String, cancel: String) {
            self.title = title
            self.text = text
            self.confirm = confirm
            self.cancel = cancel
        }
    }

    /// How the tab stands.
    public let state: State
    /// The line under the window's title.
    public let subtitle: String
    /// The saved checkups, newest first.
    public let rows: [Row]
    /// The chart. Its message says why nothing is drawn, if so.
    public let graph: TrendGraph
    /// The doctor's short line, in the right panel.
    public let doctorTitle: String
    /// The doctor's words, in short paragraphs separated by new lines.
    public let doctorText: String
    /// The doctor's face.
    public let mood: Mood
    /// Whether "Clear history" is offered in the doctor's bubble.
    public let offersClear: Bool
    /// Whether "Run checkup" is offered in the doctor's bubble.
    public let offersCheckup: Bool
    /// The question to ask, while "Clear history?" is open.
    public let confirmation: Confirmation?

    /// The tab for what is kept now.
    @MainActor
    init(
        keeper: HistoryKeeper, keep: Bool, limits: HistoryLimits, now: Date, moodFollows: Bool = true,
        timeZone: TimeZone = .current
    ) {
        let summary = keeper.summary
        let count = keeper.points.count
        let state = Self.state(keeper: keeper, keep: keep, count: count)
        let words = HistoryWords.doctor(state, count: count, needed: limits.minimumPoints)
        let calendar = HistoryWords.calendar(timeZone)
        self.state = state
        subtitle = HistoryWords.subtitle(state, summary: summary, now: now, calendar: calendar)
        rows = keeper.points.sorted { $0.takenAt > $1.takenAt }.map { point in
            Row(
                id: String(Int(point.takenAt.timeIntervalSince1970)),
                time: HistoryWords.time(point.takenAt, now: now, calendar: calendar, timeZone: timeZone),
                summary: HistoryWords.summary(of: point))
        }
        graph = TrendGraph.memory(points: keeper.points, limits: limits, timeZone: timeZone)
            .saying(keeper.unavailableMessage)
        doctorTitle = words.title
        doctorText = words.text
        mood = words.mood.shown(following: moodFollows)
        offersClear = words.clear
        offersCheckup = state == .nothingSaved
        confirmation = state == .askingToClear ? Self.confirmation : nil
    }

    /// A tab from its parts.
    public init(
        state: State, subtitle: String, rows: [Row], graph: TrendGraph, doctorTitle: String, doctorText: String,
        mood: Mood = .content, offersClear: Bool = false, offersCheckup: Bool = false,
        confirmation: Confirmation? = nil
    ) {
        self.state = state
        self.subtitle = subtitle
        self.rows = rows
        self.graph = graph
        self.doctorTitle = doctorTitle
        self.doctorText = doctorText
        self.mood = mood
        self.offersClear = offersClear
        self.offersCheckup = offersCheckup
        self.confirmation = confirmation
    }

    /// The tab before anything is known: nothing saved.
    public static let nothingSaved = HistoryContent(
        state: .nothingSaved, subtitle: "Nothing has been saved yet.", rows: [],
        graph: TrendGraph(title: "", yLabels: [], dots: [], emptyMessage: nil),
        doctorTitle: "I have not saved anything yet",
        doctorText: "Run a checkup and I will keep its numbers here, so I can show how things change.",
        offersCheckup: true)

    private static let confirmation = Confirmation(
        title: "Clear history?",
        text: "This deletes all saved checkups on this Mac, including any set-aside history files. "
            + "Nothing else is deleted.",
        confirm: "Clear", cancel: "Keep it")

    @MainActor
    private static func state(keeper: HistoryKeeper, keep: Bool, count: Int) -> State {
        if keeper.isAskingToClear { return .askingToClear }
        if keeper.justCleared { return .cleared }
        switch keeper.summary.state {
        case .notAvailableNow: return .notAvailableNow
        case .pausedUntilCleared: return .pausedUntilCleared
        case .olderSetAside: return .olderSetAside
        case .savingStopped: return .savingStopped
        case .ready: break
        }
        if !keep { return .off }
        return count == 0 ? .nothingSaved : .saved
    }

}
