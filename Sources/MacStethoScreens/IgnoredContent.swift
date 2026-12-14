/// What Settings > Ignored shows.
public struct IgnoredContent: Equatable, Sendable {
    /// One ignored finding.
    public struct Row: Equatable, Identifiable, Sendable {
        /// The finding's identity.
        public let id: String
        /// Its title.
        public let title: String
        /// When it was ignored.
        public let note: String

        /// One row.
        public init(id: String, title: String, note: String) {
            self.id = id
            self.title = title
            self.note = note
        }
    }

    /// Whether the list has been read.
    public let state: IgnoreList.State
    /// What is ignored.
    public let rows: [Row]
    /// What went wrong with the list.
    public let message: String?
    /// The doctor's face.
    public let mood: Mood

    /// The tab from its parts.
    public init(
        state: IgnoreList.State = .ready, rows: [Row] = [], message: String? = nil, moodFollows: Bool = true
    ) {
        self.state = state
        self.rows = rows
        self.message = message
        let fitting: Mood = state == .unreadable ? .puzzled : .content
        mood = fitting.shown(following: moodFollows)
    }

    @MainActor
    init(list: IgnoreList, moodFollows: Bool) {
        let rows = list.entries.map { entry in
            Row(id: entry.id, title: entry.title, note: "ignored on \(Format.date(entry.date, "yyyy-MM-dd"))")
        }
        self.init(state: list.state, rows: rows, message: list.message, moodFollows: moodFollows)
    }
}
