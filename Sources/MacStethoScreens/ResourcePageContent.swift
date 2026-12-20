import Foundation
import MacStethoCore

/// What the Processor or Memory page shows. Read only: it holds no action on a process.
public struct ResourcePageContent: Equatable, Sendable {
    /// Where the page is.
    public enum State: Equatable, Sendable {
        case notChecked
        case checking
        case switchedOff
        case couldNotCheck(CouldNotCheckReason)
        /// The list is shown. `calm` is true when nothing is wrong, or all that is wrong is ignored.
        case ready(calm: Bool)
    }

    /// How a row is coloured.
    public enum Tone: Equatable, Sendable {
        case normal, warning, bad
    }

    /// A line of a short title and value, as in "Belongs to" and "Google Chrome".
    public struct Fact: Equatable, Sendable {
        /// What the value is.
        public let label: String
        /// The value.
        public let value: String

        /// A fact with its label.
        public init(label: String, value: String) {
            self.label = label
            self.value = value
        }
    }

    /// The doctor's advice in a bubble.
    public struct Advice: Equatable, Sendable {
        /// The short line.
        public let title: String
        /// The rest, in short paragraphs separated by new lines.
        public let text: String

        /// Advice with its text.
        public init(title: String, text: String) {
            self.title = title
            self.text = text
        }
    }

    /// One process in the list.
    public struct Row: Equatable, Identifiable, Sendable {
        /// Identity of the row, as `Command.pick` takes it.
        public let id: String
        /// The executable's name.
        public let name: String
        /// What it belongs to, or why it is flagged. Empty when there is nothing to say.
        public let note: String
        /// Its amount, as "9%" or "1.8 GB".
        public let value: String
        /// The share of the bar to fill, from 0 to 1.
        public let fraction: Double
        /// How the row is coloured.
        public let tone: Tone
        /// Whether a finding about it is ignored.
        public let isIgnored: Bool

        /// One line of the list.
        public init(
            id: String, name: String, note: String, value: String, fraction: Double, tone: Tone = .normal,
            isIgnored: Bool = false
        ) {
            self.id = id
            self.name = name
            self.note = note
            self.value = value
            self.fraction = fraction
            self.tone = tone
            self.isIgnored = isIgnored
        }
    }

    /// A small line of saved numbers under a panel's facts.
    public struct Series: Equatable, Sendable {
        /// What the line shows, as "Memory, from my notes".
        public let caption: String
        /// The numbers, oldest first, from 0 to 100 of the largest.
        public let values: [Double]

        /// A line with its caption.
        public init(caption: String, values: [Double]) {
            self.caption = caption
            self.values = values
        }
    }

    /// A way from a panel to another page about the same process. It only shows, never acts on it.
    public enum Link: Equatable, Sendable {
        /// Opens the Processes page on this process, by name and start time.
        case showInProcesses(name: String, startedAt: Date?)
        /// Opens the Processes page on its Ports list.
        case showPorts
    }

    /// The panel for the process picked. It never offers an action.
    public struct Detail: Equatable, Sendable {
        /// The executable's name.
        public let title: String
        /// A tag such as "Stuck" or "Part of macOS", if one applies.
        public let tag: String?
        /// How the tag is coloured. Normal for the quiet ones: part of macOS and ignored.
        public let tagTone: Tone
        /// What it is.
        public let why: String
        /// What is known about it, and what is not.
        public let note: String
        /// Its numbers.
        public let facts: [Fact]
        /// Whether it is part of macOS.
        public let isSystem: Bool
        /// The process's line from the saved checkups, if it has one.
        public let extra: Series?
        /// Ways to other pages about it. Empty on the Processes page, which already shows it.
        public let links: [Link]

        /// A panel for one process.
        public init(
            title: String, tag: String?, tagTone: Tone = .normal, why: String, note: String, facts: [Fact],
            isSystem: Bool, extra: Series? = nil, links: [Link] = []
        ) {
            self.title = title
            self.tag = tag
            self.tagTone = tagTone
            self.why = why
            self.note = note
            self.facts = facts
            self.isSystem = isSystem
            self.extra = extra
            self.links = links
        }
    }

    /// Where the page is.
    public let state: State
    /// The window's title.
    public let title: String
    /// The line under the title.
    public let subtitle: String
    /// The processes, in the order shown. Empty unless the page is ready.
    public let rows: [Row]
    /// What the doctor says. For a page without a list, it is the whole message.
    public let advice: Advice
    /// The panel for the row picked, if any.
    public let detail: Detail?
    /// The doctor's face beside the advice.
    public let mood: Mood
    /// The id of the row whose panel is shown, if any.
    public let selected: String?
    /// The chart of saved checkups. Its frame is always drawn, with a message over it when it has no line.
    public let graph: TrendGraph

    /// A page from its parts.
    public init(
        state: State, title: String, subtitle: String, rows: [Row] = [], advice: Advice, detail: Detail? = nil,
        selected: String? = nil, mood: Mood = .content,
        graph: TrendGraph = TrendGraph(title: "", yLabels: [], dots: [], emptyMessage: nil)
    ) {
        self.mood = mood
        self.selected = selected
        self.state = state
        self.title = title
        self.subtitle = subtitle
        self.rows = rows
        self.advice = advice
        self.detail = detail
        self.graph = graph
    }
}
