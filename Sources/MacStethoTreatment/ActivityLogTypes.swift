import Foundation
import MacStethoCore

/// Why the activity log could not be read or written.
public enum ActivityError: Error, Equatable, Sendable {
    /// The key is only unavailable for now, such as a locked Keychain. Nothing was changed.
    case notAvailableNow
    /// The log cannot be read or written, or it is paused because three files were set aside.
    case unreadable
}

/// The bounds on the log.
public enum ActivityLimits {
    /// The log keeps the newest 5,000 entries. Older ones are dropped when it is written.
    public static let newestKept = 5_000
}

/// One line of what a cleanup did. It holds the item's name, never a path.
public struct ActivityEntry: Codable, Equatable, Sendable {
    /// What happened to the item.
    public enum Result: String, Codable, Sendable {
        /// Written before the first removal, to prove the log can be written.
        case started
        /// Removed from the disk.
        case removed
        /// Already gone when its turn came, so nothing was freed.
        case alreadyGone
        /// It could not be removed.
        case failed
    }

    /// When it happened.
    public let at: Date  // swiftlint:disable:this identifier_name
    /// The finding the item belongs to.
    public let findingID: String
    /// The item's name, such as a project folder's name or a cache's name. Never a path.
    public let name: String
    /// How much space the item held.
    public let bytes: Int64
    /// Whether it was deleted or moved to the Trash.
    public let method: RemovalMethod
    /// What happened.
    public let result: Result

    /// An entry.
    public init(
        at: Date,  // swiftlint:disable:this identifier_name
        findingID: String, name: String, bytes: Int64, method: RemovalMethod, result: Result
    ) {
        self.at = at
        self.findingID = findingID
        self.name = name
        self.bytes = bytes
        self.method = method
        self.result = result
    }
}

/// Keeps what a cleanup did.
public protocol ActivityLogging: Sendable {
    /// Adds entries and writes the log. Throws if it cannot be written.
    func append(_ entries: [ActivityEntry]) async throws
    /// Every kept entry, oldest first.
    func entries() async throws -> [ActivityEntry]
    /// The bytes freed since this time. Only entries with the result `removed` and the method `delete` count,
    /// because an item moved to the Trash frees nothing until the Trash is emptied.
    func freedBytes(since: Date) async throws -> Int64
}
