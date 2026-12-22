import Foundation
import MacStethoCore

/// What happened when an item was removed without an error.
public enum RemovalOutcome: Sendable {
    /// The item was removed, by delete or to the Trash.
    case removed
    /// The item was not there when its turn came, so nothing was freed.
    case alreadyGone
}

/// Removes one item from the disk.
public protocol Removing: Sendable {
    /// Removes the item at this place, by delete or to the Trash. A link is removed as a link, never what it
    /// points to. Throws if the item could not be removed; the error never holds a path.
    func remove(_ location: CleanupLocation, how: RemovalMethod) async throws -> RemovalOutcome
}

/// Why a cleanup did not start. When it is refused, nothing is removed.
public enum Refusal: Error, Equatable, Sendable {
    /// The ignore list cannot be read, so no cleanup runs.
    case ignoreListUnreadable
    /// The activity log cannot be written, and nothing may be removed without a record.
    case recordNotWritable
    /// A cleanup is already in progress on this treater. The one in progress is not changed.
    case alreadyRunning
}

/// What a cleanup did. It holds item ids, never a path.
public struct TreatmentResult: Equatable, Sendable {
    /// The ids of the items removed.
    public let removed: [String]
    /// The ids of the items already gone when their turn came. They freed nothing and did not fail.
    public let alreadyGone: [String]
    /// The ids of the items that could not be removed.
    public let failed: [String]
    /// The space the Mac really gained: items removed by delete only. Trash, already gone and failed items
    /// count nothing.
    public let freedBytes: Int64
    /// The space of items removed to the Trash. It is freed only when the Trash is emptied. Together with
    /// `freedBytes` it is never more than the plan's total.
    public let movedToTrashBytes: Int64
    /// Whether the user stopped the cleanup before every item had its turn.
    public let stoppedEarly: Bool
    /// Whether the cleanup stopped because the activity log could no longer be written.
    public let recordStopped: Bool
    /// The id of an item that was removed but whose log entry could not be written, or nil.
    public let unrecorded: String?

    /// A result.
    public init(
        removed: [String], alreadyGone: [String], failed: [String], freedBytes: Int64, movedToTrashBytes: Int64,
        stoppedEarly: Bool, recordStopped: Bool, unrecorded: String?
    ) {
        self.removed = removed
        self.alreadyGone = alreadyGone
        self.failed = failed
        self.freedBytes = freedBytes
        self.movedToTrashBytes = movedToTrashBytes
        self.stoppedEarly = stoppedEarly
        self.recordStopped = recordStopped
        self.unrecorded = unrecorded
    }
}

/// How far a cleanup has got.
public enum TreatmentProgress: Sendable {
    /// The record was written and removal begins.
    case started(total: Int)
    /// One more item had its turn. The name is the item's name, never a path.
    case item(done: Int, total: Int, name: String)
    /// The cleanup ended.
    case finished(TreatmentResult)
}

/// Runs a cleanup: refuses when it must, then removes one item at a time and records each one.
public actor Treater {
    private let remover: any Removing
    private let log: any ActivityLogging
    private let now: @Sendable () -> Date
    private var stopRequested = false
    private var isRunning = false
    private var lastEntryTime: Date?

    /// A treater that removes through `remover`, records in `log` and reads the time from `now`.
    public init(remover: any Removing, log: any ActivityLogging, now: @escaping @Sendable () -> Date) {
        self.remover = remover
        self.log = log
        self.now = now
    }

    /// Runs the plan. The stream ends with `finished`, or throws a `Refusal` before anything is removed.
    /// A second run while one is in progress throws `Refusal.alreadyRunning` and changes nothing.
    /// Ending the stream early stops the cleanup after the item in progress.
    public func run(_ plan: TreatmentPlan, ignoreListReadable: Bool) -> AsyncThrowingStream<TreatmentProgress, Error> {
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: TreatmentProgress.self)
        guard !isRunning else {
            continuation.finish(throwing: Refusal.alreadyRunning)
            return stream
        }
        isRunning = true
        stopRequested = false
        let task = Task {
            await self.perform(plan, ignoreListReadable: ignoreListReadable, progress: continuation)
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    /// Ends the cleanup once the item in progress is done. Items not yet started are left untouched.
    public func stopAfterCurrent() {
        stopRequested = true
    }

    /// Runs the plan into the stream, and always clears the running flag when it ends, however it ends.
    private func perform(
        _ plan: TreatmentPlan, ignoreListReadable: Bool,
        progress: AsyncThrowingStream<TreatmentProgress, Error>.Continuation
    ) async {
        defer { isRunning = false }
        do {
            let result = try await treat(plan, ignoreListReadable: ignoreListReadable, progress: progress)
            progress.yield(.finished(result))
            progress.finish()
        } catch {
            progress.finish(throwing: error)
        }
    }

    private func treat(
        _ plan: TreatmentPlan, ignoreListReadable: Bool,
        progress: AsyncThrowingStream<TreatmentProgress, Error>.Continuation
    ) async throws -> TreatmentResult {
        guard ignoreListReadable else { throw Refusal.ignoreListUnreadable }
        let items = Self.once(plan.items)
        var tally = Tally(cap: plan.totalBytes)
        guard let first = items.first else {
            progress.yield(.started(total: 0))
            return tally.result
        }
        try await probe(first)
        progress.yield(.started(total: items.count))
        for (index, item) in items.enumerated() {
            if stopRequested || Task.isCancelled {
                tally.stoppedEarly = true
                break
            }
            let result = await removeOne(item)
            tally.count(item, result)
            do {
                try await log.append([entry(item, result, bytes: item.bytes)])
            } catch {
                tally.recordStopped = true
                if result == .removed { tally.unrecorded = item.id }
            }
            progress.yield(.item(done: index + 1, total: items.count, name: item.name))
            if tally.recordStopped { break }
        }
        return tally.result
    }

    /// Writes the `started` entry before anything is removed. If it cannot be written, nothing is removed.
    private func probe(_ first: CleanupItem) async throws {
        lastEntryTime = nil
        do {
            try await log.append([entry(first, .started, bytes: 0)])
        } catch {
            throw Refusal.recordNotWritable
        }
    }

    private func removeOne(_ item: CleanupItem) async -> ActivityEntry.Result {
        do {
            switch try await remover.remove(item.location, how: item.method) {
            case .removed: return .removed
            case .alreadyGone: return .alreadyGone
            }
        } catch {
            return .failed
        }
    }

    /// An entry whose time is always after the one before it, so the log's order is stable.
    private func entry(_ item: CleanupItem, _ result: ActivityEntry.Result, bytes: Int64) -> ActivityEntry {
        var time = now()
        if let lastEntryTime, time <= lastEntryTime {
            time = lastEntryTime.addingTimeInterval(0.001)
        }
        lastEntryTime = time
        return ActivityEntry(
            at: time, findingID: item.findingID, name: item.name, bytes: bytes, method: item.method, result: result)
    }

    /// Each item once, in plan order, so the same item is never removed or counted twice.
    private static func once(_ items: [CleanupItem]) -> [CleanupItem] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }
}

/// What a run has done so far.
private struct Tally {
    let cap: Int64
    var removed: [String] = []
    var alreadyGone: [String] = []
    var failed: [String] = []
    var freed: Int64 = 0
    var trashed: Int64 = 0
    var stoppedEarly = false
    var recordStopped = false
    var unrecorded: String?

    mutating func count(_ item: CleanupItem, _ result: ActivityEntry.Result) {
        switch result {
        case .removed:
            removed.append(item.id)
            switch item.method {
            case .delete: freed += max(item.bytes, 0)
            case .trash: trashed += max(item.bytes, 0)
            }
        case .alreadyGone: alreadyGone.append(item.id)
        case .failed: failed.append(item.id)
        case .started: break
        }
    }

    /// The result, with freed and trashed space together never above the plan's total.
    var result: TreatmentResult {
        let freedBytes = min(freed, max(cap, 0))
        return TreatmentResult(
            removed: removed, alreadyGone: alreadyGone, failed: failed, freedBytes: freedBytes,
            movedToTrashBytes: min(trashed, max(cap, 0) - freedBytes), stoppedEarly: stoppedEarly,
            recordStopped: recordStopped, unrecorded: unrecorded)
    }
}
