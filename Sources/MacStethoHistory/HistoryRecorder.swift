import Foundation
import MacStethoCore
import MacStethoSettings

/// The rules for what a history keeps, shared by every store.
public struct HistoryRetention {
    private let now: Date
    private let limits: HistoryLimits
    private let size: ([HistoryPoint]) -> Int

    /// The rules at this time, with these limits. `size` says how many bytes a list of points takes.
    public init(now: Date, limits: HistoryLimits, size: @escaping ([HistoryPoint]) -> Int) {
        self.now = now
        self.limits = limits
        self.size = size
    }

    /// The points to keep after adding one, and whether the new point was refused because it alone is too big.
    /// Points older than the keep days go first, then the oldest points until the rest fits the size cap.
    public func adding(_ point: HistoryPoint, to existing: [HistoryPoint]) -> (
        kept: [HistoryPoint], savingStopped: Bool
    ) {
        adding([point], to: existing)
    }

    /// The same rules for several points at once. The answer says the points were refused only when the
    /// newest one alone is too big.
    public func adding(_ points: [HistoryPoint], to existing: [HistoryPoint]) -> (
        kept: [HistoryPoint], savingStopped: Bool
    ) {
        let oldestAllowed = now.addingTimeInterval(-Double(limits.keepDays) * 86_400)
        let current = existing.filter { $0.takenAt >= oldestAllowed }
        // A point already older than the keep days is not worth adding, which matters for a batch.
        let fresh = points.count == 1 ? points : points.filter { $0.takenAt >= oldestAllowed }
        guard !fresh.isEmpty else { return (current, false) }
        let cap = limits.sizeCapMegabytes * 1_000_000
        var all = current + fresh
        while all.count > 1 && size(all) > cap {
            all.removeFirst()
        }
        guard size(all) <= cap else { return (current, true) }
        return (all, false)
    }
}

/// Turns a finished checkup into a point of the history.
public struct HistoryRecorder: Sendable {
    private let store: any HistoryStoring

    /// A recorder that saves into this store.
    public init(store: any HistoryStoring) {
        self.store = store
    }

    /// The point a checkup makes: every number that was read, and the busiest few processes. A check that
    /// could not run leaves a gap, never a zero. `nil` when no number was read at all.
    public static func point(from results: CheckupResults, takenAt: Date, processesPerPoint: Int) -> HistoryPoint? {
        var readings: [HistoryReading] = []
        for result in results.results {
            guard case .checked = result.outcome else { continue }
            readings += result.readings.map {
                HistoryReading(checkID: result.checkID, name: $0.name, value: $0.value, unit: $0.unit)
            }
        }
        guard !readings.isEmpty else { return nil }
        let rows = results.results.flatMap { $0.details?.rows ?? [] }
        return HistoryPoint(
            takenAt: takenAt, readings: readings, processes: busiest(rows, count: processesPerPoint))
    }

    /// Saves the checkup. Nothing is saved when it read no number. A store that fails is not an error for the
    /// checkup, so the answer is the store's own summary of itself, or `nil` when nothing was saved.
    public func record(_ results: CheckupResults, takenAt: Date, limits: HistoryLimits) async -> HistorySummary? {
        guard let point = Self.point(from: results, takenAt: takenAt, processesPerPoint: limits.processesPerPoint)
        else { return nil }
        do {
            return try await store.append(point, limits: limits)
        } catch {
            return await store.summary()
        }
    }

    /// One entry for each process, told apart by name and start time, with what each check read about it.
    private static func busiest(_ rows: [ResourceRow], count: Int) -> [HistoryProcess] {
        struct Key: Hashable {
            let name: String
            let startedAt: Date
        }
        var merged: [Key: HistoryProcess] = [:]
        var order: [Key] = []
        for row in rows {
            guard let startedAt = row.startedAt else { continue }
            let key = Key(name: row.name, startedAt: startedAt)
            let before = merged[key]
            if before == nil { order.append(key) }
            merged[key] = HistoryProcess(
                name: row.name, startedAt: startedAt, ownerName: row.ownerName ?? before?.ownerName,
                percent: row.percent ?? before?.percent, bytes: row.bytes ?? before?.bytes,
                port: row.port ?? before?.port)
        }
        let processes = order.compactMap { merged[$0] }
        let sorted = processes.sorted { left, right in
            (left.bytes ?? -1, left.percent ?? -1) > (right.bytes ?? -1, right.percent ?? -1)
        }
        return Array(sorted.prefix(count))
    }
}
