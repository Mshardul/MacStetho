import Foundation
import MacStethoCore

/// What the Network page shows.
public struct NetworkPageContent: Equatable, Sendable {
    /// Where the page is.
    public enum State: Equatable, Sendable {
        case ready
        case checking
    }

    /// One app or unowned process in today's list.
    public struct Row: Equatable, Identifiable, Sendable {
        /// The owning app or process name.
        public let id: String
        /// The name shown.
        public let name: String
        /// The line under the name.
        public let note: String
        /// Today's bytes, as "1.8 GB".
        public let value: String
        /// Share of the top row, from 0 to 100.
        public let percent: Double
        /// How the row is coloured.
        public let tone: ResourcePageContent.Tone

        /// A network row.
        public init(
            id: String, name: String, note: String, value: String, percent: Double,
            tone: ResourcePageContent.Tone = .normal
        ) {
            self.id = id
            self.name = name
            self.note = note
            self.value = value
            self.percent = percent
            self.tone = tone
        }
    }

    /// Where the page is.
    public let state: State
    /// The window title.
    public let title: String
    /// The line under the title.
    public let subtitle: String
    /// The traffic graph.
    public let graph: TrendGraph
    /// The heading over the list.
    public let listHeading: String
    /// Apps ranked by bytes today.
    public let rows: [Row]
    /// The empty or failed list sentence.
    public let emptyMessage: String?
    /// The doctor's advice.
    public let advice: ResourcePageContent.Advice
    /// The picked row.
    public let selected: String?
    /// The panel for the picked row.
    public let detail: ResourcePageContent.Detail?
    /// The doctor's face.
    public let mood: Mood
    /// Whether Check now is offered in the left column.
    public let needsCheck: Bool
    /// Whether Read again is offered in the header.
    public let showsReadAgain: Bool
    /// Whether Check again is offered after a failed checkup.
    public let failed: Bool

    /// The page from its parts.
    public init(
        state: State, title: String, subtitle: String, graph: TrendGraph, listHeading: String, rows: [Row],
        emptyMessage: String?, advice: ResourcePageContent.Advice, selected: String?,
        detail: ResourcePageContent.Detail?, mood: Mood, needsCheck: Bool, showsReadAgain: Bool, failed: Bool
    ) {
        self.state = state
        self.title = title
        self.subtitle = subtitle
        self.graph = graph
        self.listHeading = listHeading
        self.rows = rows
        self.emptyMessage = emptyMessage
        self.advice = advice
        self.selected = selected
        self.detail = detail
        self.mood = mood
        self.needsCheck = needsCheck
        self.showsReadAgain = showsReadAgain
        self.failed = failed
    }

    /// Before anything is known.
    public static let empty = NetworkPageContent(
        state: .ready, title: "Network", subtitle: "",
        graph: TrendGraph(title: "", yLabels: [], dots: [], emptyMessage: nil),
        listHeading: "Using the network today", rows: [], emptyMessage: nil,
        advice: ResourcePageContent.Advice(title: "Network", text: ""), selected: nil, detail: nil,
        mood: .content, needsCheck: true, showsReadAgain: false, failed: false)
}
