import Foundation
import MacStethoSettings

/// How the saved history stands.
public enum HistoryState: Equatable, Sendable {
    /// Working as usual.
    case ready
    /// The key is locked or refused for now. Nothing was changed.
    case notAvailableNow
    /// An older history could not be read. It was kept, and a new one started.
    case olderSetAside
    /// One checkup alone is bigger than the size limit, so nothing more is saved.
    case savingStopped
    /// Older history could not be read three times already. The newest one is left where it is and nothing
    /// is saved until the user clears the history.
    case pausedUntilCleared
}

/// What is kept, in numbers.
public struct HistorySummary: Equatable, Sendable {
    /// How the history stands.
    public let state: HistoryState
    /// How many checkups are kept.
    public let pointCount: Int
    /// When the oldest kept checkup ran.
    public let oldest: Date?
    /// How much space the history takes.
    public let bytes: Int

    /// A summary of the kept history.
    public init(state: HistoryState, pointCount: Int, oldest: Date?, bytes: Int) {
        self.state = state
        self.pointCount = pointCount
        self.oldest = oldest
        self.bytes = bytes
    }
}

/// Why the history could not be used. Fixed reasons, so no private text gets out.
public enum HistoryError: Error, Equatable, Sendable {
    /// The key is locked or refused for now.
    case notAvailableNow
    /// The history cannot be read or written.
    case unreadable
}

extension HistoryStoring {
    /// A store that has no cheaper way adds the points one by one.
    public func append(_ points: [HistoryPoint], limits: HistoryLimits) async throws -> HistorySummary {
        for point in points { _ = try await append(point, limits: limits) }
        return await summary()
    }
}

/// Keeps the saved checkups.
public protocol HistoryStoring: Sendable {
    /// Adds a checkup, then applies the limits: old points go first, then the oldest until it fits.
    func append(_ point: HistoryPoint, limits: HistoryLimits) async throws -> HistorySummary
    /// Adds several points with one rewrite of the store, then applies the limits once.
    func append(_ points: [HistoryPoint], limits: HistoryLimits) async throws -> HistorySummary
    /// The checkups since this time, oldest first.
    func points(since: Date) async throws -> [HistoryPoint]
    /// What is kept, without reading the points.
    func summary() async -> HistorySummary
    /// Deletes every checkup and every set-aside history file.
    func clear() async throws
}
