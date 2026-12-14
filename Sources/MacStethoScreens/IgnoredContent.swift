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

    /// The tab from its parts.
    public init(state: IgnoreList.State = .ready, rows: [Row] = [], message: String? = nil) {
        self.state = state
        self.rows = rows
        self.message = message
    }

    @MainActor
    init(list: IgnoreList) {
        let rows = list.entries.map { entry in
            Row(id: entry.id, title: entry.title, note: "ignored on \(Format.date(entry.date, "yyyy-MM-dd"))")
        }
        self.init(state: list.state, rows: rows, message: list.message)
    }
}
