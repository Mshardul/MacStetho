import Foundation
import MacStethoCore
import MacStethoSettings
import Observation

/// The ignore list in use. Its work is done one piece at a time, in the order asked.
@MainActor @Observable
public final class IgnoreList {
    /// Whether the saved list has been read.
    public enum State: Equatable, Sendable {
        case loading, ready, unreadable
    }

    /// Whether the saved list has been read.
    public private(set) var state = State.loading
    /// What is ignored. Empty unless the list is ready.
    public private(set) var entries: [IgnoredFinding] = []
    /// What to tell the user after something went wrong.
    public private(set) var message: String?

    @ObservationIgnored private var pending: Task<Void, Never>?
    private let store: any IgnoreStoring

    /// A list kept in `store`.
    public init(store: any IgnoreStoring) {
        self.store = store
    }

    /// Reads the saved list, or tries again.
    public func load() {
        state = .loading
        enqueue { await self.read() }
    }

    /// Ignores a finding at its present level.
    public func ignore(_ finding: Finding, checkID: String, date: Date) {
        let entry = IgnoredFinding(
            id: finding.id, checkID: checkID, title: finding.title, level: finding.level, date: date)
        enqueue {
            let kept = self.entries.filter { $0.id != entry.id }
            await self.replace(with: kept + [entry], failure: "I could not save that, so it is still shown.")
        }
    }

    /// Shows a finding again.
    public func stopIgnoring(id: String) {
        enqueue {
            let kept = self.entries.filter { $0.id != id }
            await self.replace(with: kept, failure: "I could not save that, so it is still ignored.")
        }
    }

    /// Sets an unreadable list aside and begins an empty one.
    public func startNew() {
        enqueue {
            // A retry asked for just before may have read the list after all.
            guard self.state == .unreadable else { return }
            do {
                try await self.store.startNew()
                self.entries = []
                self.message = nil
                self.state = .ready
            } catch {
                self.message = "I could not set the old list aside."
            }
        }
    }

    /// Forgets each entry whose check ran and found its problem gone or worse.
    public func reconcile(_ results: CheckupResults) {
        enqueue {
            guard self.state == .ready else { return }
            let kept = self.entries.filter { Self.stillApplies($0, to: results) }
            guard kept != self.entries else { return }
            self.entries = kept
            // If this fails, the next checkup finds the same and writes it again.
            try? await self.store.save(kept)
        }
    }

    /// Forgets what was last said to the user.
    public func dismissMessage() {
        message = nil
    }

    /// Whether a finding is left out of what the screens suggest.
    public func hides(_ finding: Finding) -> Bool {
        entries.contains { $0.id == finding.id && finding.level <= $0.level }
    }

    /// Returns when the work asked for so far is done.
    public func wait() async {
        await pending?.value
    }

    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        let previous = pending
        pending = Task {
            await previous?.value
            await work()
        }
    }

    private func read() async {
        do {
            entries = try await store.load()
            state = .ready
        } catch {
            entries = []
            state = .unreadable
        }
        message = nil
    }

    private func replace(with changed: [IgnoredFinding], failure: String) async {
        guard state == .ready else { return }
        do {
            try await store.save(changed)
            entries = changed
            message = nil
        } catch {
            message = failure
        }
    }

    private static func stillApplies(_ entry: IgnoredFinding, to results: CheckupResults) -> Bool {
        let outcome = results.results.first { $0.checkID == entry.checkID }?.outcome
        guard case .checked(let findings) = outcome else { return true }
        return findings.contains { $0.id == entry.id && $0.level <= entry.level }
    }
}
