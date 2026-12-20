import MacStethoCore

/// The three lists of the Processes page, over the same processes.
public enum ProcessesView: String, CaseIterable, Sendable {
    case byApp = "By app"
    case all = "All"
    case ports = "Ports"
}

/// What the lists are sorted by.
public enum ProcessesSort: String, CaseIterable, Sendable {
    case name = "Name"
    case processor = "Processor"
    case memory = "Memory"
    case since = "Running since"
}

/// Where the user is on the Processes page: the list shown, the search, the sort, the open groups and the pick.
struct ProcessesNavigation: Equatable {
    var view = ProcessesView.byApp
    var query = ""
    var sort = ProcessesSort.name
    var openGroups: Set<String> = []
    var picked: String?
}

/// What the Processes page shows. Read only: it holds no action on a process.
public struct ProcessesPageContent: Equatable, Sendable {
    /// Where the page is.
    public enum State: Equatable, Sendable {
        case notRead
        case reading
        case couldNotCheck(CouldNotCheckReason)
        case ready
    }

    /// An app, macOS, or the processes with no app or an owner not known, with its processes under it.
    public struct Group: Equatable, Identifiable, Sendable {
        /// Identity of the group, as the open groups hold it.
        public let id: String
        /// The app's name, "macOS", "Not part of an app" or "Owner not known".
        public let name: String
        /// How many processes it holds, as "9 helpers".
        public let note: String
        /// Processor use summed over its processes, "at least" when one could not be read.
        public let processor: String
        /// Memory summed over its processes, "at least" when one could not be read.
        public let memory: String
        /// Whether its processes are shown.
        public let isOpen: Bool
        /// Its processes, in the order shown. Drawn only while the group is open.
        public let children: [Row]
        /// A line for processes not listed under it, if any.
        public let moreNote: String?

        /// A group with its processes.
        public init(
            id: String, name: String, note: String, processor: String, memory: String, isOpen: Bool, children: [Row],
            moreNote: String? = nil
        ) {
            self.id = id
            self.name = name
            self.note = note
            self.processor = processor
            self.memory = memory
            self.isOpen = isOpen
            self.children = children
            self.moreNote = moreNote
        }
    }

    /// One process. A figure that could not be read says "not shown", never 0.
    public struct Row: Equatable, Identifiable, Sendable {
        /// The process's key: its number and start time.
        public let id: String
        /// The executable's name.
        public let name: String
        /// What it belongs to, or who started it in a group.
        public let note: String
        /// Processor use, as "9%".
        public let processor: String
        /// Memory held, as "1.8 GB".
        public let memory: String
        /// When it started, as "Today 08:40" or "3 days ago".
        public let since: String

        /// One line of a list.
        public init(id: String, name: String, note: String, processor: String, memory: String, since: String) {
            self.id = id
            self.name = name
            self.note = note
            self.processor = processor
            self.memory = memory
            self.since = since
        }
    }

    /// One port a process listens on. A process with several ports has a row for each.
    public struct PortRow: Equatable, Identifiable, Sendable {
        /// The process's key, then a colon and the port, so each row is its own. Not for picking: use `processKey`.
        public let id: String
        /// The key of the process that listens, as a pick and `selected` hold it.
        public let processKey: String
        /// The port number.
        public let port: Int
        /// The executable's name.
        public let name: String
        /// What it belongs to.
        public let note: String
        /// When it started.
        public let since: String

        /// One port of a process.
        public init(id: String, processKey: String, port: Int, name: String, note: String, since: String) {
            self.id = id
            self.processKey = processKey
            self.port = port
            self.name = name
            self.note = note
            self.since = since
        }
    }

    /// Where the page is.
    public let state: State
    /// The window's title.
    public let title: String
    /// The line under the title.
    public let subtitle: String
    /// The list shown.
    public let view: ProcessesView
    /// What was typed in the search box.
    public let query: String
    /// What the lists are sorted by.
    public let sort: ProcessesSort
    /// The By app groups. Empty unless that list is shown.
    public let groups: [Group]
    /// The All rows. Empty unless that list is shown.
    public let rows: [Row]
    /// The Ports rows. Empty unless that list is shown.
    public let ports: [PortRow]
    /// The panel for the process picked, if any.
    public let detail: ResourcePageContent.Detail?
    /// What the doctor says. For a page without a list, it is the whole message.
    public let advice: ResourcePageContent.Advice
    /// The doctor's face beside the advice.
    public let mood: Mood
    /// The key of the process picked, if it is in the list.
    public let selected: String?
    /// A note at the bottom left, as the cap note, if any.
    public let notice: String?
    /// What the list says when it has nothing to show, if so.
    public let emptyMessage: String?

    /// The page before the first reading.
    public static var notRead: ProcessesPageContent { ProcessesContent.notRead }

    /// A page from its parts.
    public init(
        state: State, title: String, subtitle: String, view: ProcessesView = .byApp, query: String = "",
        sort: ProcessesSort = .name, groups: [Group] = [], rows: [Row] = [], ports: [PortRow] = [],
        detail: ResourcePageContent.Detail? = nil, advice: ResourcePageContent.Advice, mood: Mood = .content,
        selected: String? = nil, notice: String? = nil, emptyMessage: String? = nil
    ) {
        self.state = state
        self.title = title
        self.subtitle = subtitle
        self.view = view
        self.query = query
        self.sort = sort
        self.groups = groups
        self.rows = rows
        self.ports = ports
        self.detail = detail
        self.advice = advice
        self.mood = mood
        self.selected = selected
        self.notice = notice
        self.emptyMessage = emptyMessage
    }
}
