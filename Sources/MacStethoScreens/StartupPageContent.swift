import MacStethoCore

/// What the Startup page shows. It acts on nothing itself: every change goes through a command.
public struct StartupPageContent: Equatable, Sendable {
    /// Where the page is.
    public enum State: Equatable, Sendable {
        case notRead
        case reading
        case couldNotCheck(CouldNotCheckReason)
        case ready
    }

    /// One thing that starts on its own. A figure that could not be read says "not shown", never 0.
    public struct Row: Equatable, Identifiable, Sendable {
        /// The item's label.
        public let id: String
        /// The executable's name, else the label.
        public let name: String
        /// What it belongs to, and that its program is not on this Mac when that is so.
        public let note: String
        /// Memory held now, "not running" or "not shown".
        public let memory: String
        /// Whether it will start next time.
        public let isOn: Bool
        /// Whether the app may switch it. False for items that start for every user or with the Mac.
        public let canSwitch: Bool

        /// One line of the list.
        public init(id: String, name: String, note: String, memory: String, isOn: Bool, canSwitch: Bool) {
            self.id = id
            self.name = name
            self.note = note
            self.memory = memory
            self.isOn = isOn
            self.canSwitch = canSwitch
        }
    }

    /// The panel for the item picked.
    public struct Panel: Equatable, Sendable {
        /// The item's name.
        public let title: String
        /// The risk of switching it off, always "Careful".
        public let tag: String
        /// What is known about it. Never a guess.
        public let why: String
        /// What switching it off loses. Empty when the app may not switch it.
        public let lose: String
        /// What is known about it: owner, who it starts for, memory, its program.
        public let facts: [ResourcePageContent.Fact]
        /// Where to go instead, for an item the app may not switch.
        public let instructions: String?
        /// What is true of it now when it is switched off.
        public let status: String?
        /// Whether a Switch off button is offered.
        public let canSwitchOff: Bool
        /// Whether a Switch on button is offered.
        public let canSwitchOn: Bool

        /// A panel from its parts.
        public init(
            title: String, tag: String, why: String, lose: String, facts: [ResourcePageContent.Fact],
            instructions: String?, status: String?, canSwitchOff: Bool, canSwitchOn: Bool
        ) {
            self.title = title
            self.tag = tag
            self.why = why
            self.lose = lose
            self.facts = facts
            self.instructions = instructions
            self.status = status
            self.canSwitchOff = canSwitchOff
            self.canSwitchOn = canSwitchOn
        }
    }

    /// The question asked before an item is switched off from the list.
    public struct Dialog: Equatable, Sendable {
        /// "Switch off NAME?"
        public let title: String
        /// What is lost.
        public let text: String
        /// The button that does it.
        public let confirm: String
        /// The button that does not.
        public let cancel: String

        /// A dialog from its parts.
        public init(title: String, text: String, confirm: String, cancel: String) {
            self.title = title
            self.text = text
            self.confirm = confirm
            self.cancel = cancel
        }
    }

    /// Where the page is.
    public let state: State
    /// The window's title.
    public let title: String
    /// The line under the title.
    public let subtitle: String
    /// The items, in the order shown. Empty unless the page is ready.
    public let rows: [Row]
    /// The key of the item picked, if it is in the list.
    public let selected: String?
    /// The panel for the item picked, if any.
    public let panel: Panel?
    /// What the doctor says. For a page without a list, it is the whole message.
    public let advice: ResourcePageContent.Advice
    /// The doctor's face beside the advice.
    public let mood: Mood
    /// Lines at the bottom left. They push nothing aside.
    public let notices: [String]
    /// The question over the page, if one is being asked.
    public let dialog: Dialog?
    /// What the list says when it has nothing to show.
    public let emptyMessage: String?

    /// The page before the first reading.
    public static var notRead: StartupPageContent { StartupContent.notRead }

    /// A page from its parts.
    public init(
        state: State, title: String, subtitle: String, rows: [Row] = [], selected: String? = nil,
        panel: Panel? = nil, advice: ResourcePageContent.Advice, mood: Mood = .content, notices: [String] = [],
        dialog: Dialog? = nil, emptyMessage: String? = nil
    ) {
        self.state = state
        self.title = title
        self.subtitle = subtitle
        self.rows = rows
        self.selected = selected
        self.panel = panel
        self.advice = advice
        self.mood = mood
        self.notices = notices
        self.dialog = dialog
        self.emptyMessage = emptyMessage
    }
}
