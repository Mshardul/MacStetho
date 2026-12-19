import Foundation
import MacStethoSettings

/// A history that lives only in memory. It follows the same rules as the encrypted file, so tests and
/// previews can use it with made-up data.
public actor InMemoryHistoryStore: HistoryStoring {
    private var points: [HistoryPoint]
    private var state: HistoryState
    private let now: @Sendable () -> Date

    /// A store holding these points.
    public init(
        points: [HistoryPoint] = [], state: HistoryState = .ready, now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.points = points
        self.state = state
        self.now = now
    }

    /// Adds a checkup under the retention rules.
    public func append(_ point: HistoryPoint, limits: HistoryLimits) async throws -> HistorySummary {
        let rules = HistoryRetention(now: now(), limits: limits) { list in
            (try? JSONEncoder().encode(list).count) ?? 0
        }
        let result = rules.adding(point, to: points)
        points = result.kept
        if result.savingStopped { state = .savingStopped }
        return summarised()
    }

    /// The points since this time.
    public func points(since: Date) async throws -> [HistoryPoint] {
        points.filter { $0.takenAt >= since }
    }

    /// What is kept.
    public func summary() async -> HistorySummary {
        summarised()
    }

    /// Deletes every point.
    public func clear() async throws {
        points = []
        state = .ready
    }

    private func summarised() -> HistorySummary {
        let size = (try? JSONEncoder().encode(points).count) ?? 0
        return HistorySummary(state: state, pointCount: points.count, oldest: points.first?.takenAt, bytes: size)
    }
}
