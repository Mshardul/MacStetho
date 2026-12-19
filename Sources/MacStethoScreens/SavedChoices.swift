import MacStethoSettings
import Observation

/// The choices made on screen, as in use. They are read and saved one at a time, in the order asked.
@MainActor @Observable
final class SavedChoices {
    private(set) var current = Preferences()
    /// What to tell the user when the saved choices could not be read.
    private(set) var notice: String?
    /// What to tell the user when a choice could not be saved.
    private(set) var message: String?

    @ObservationIgnored private var pending: Task<Void, Never>?
    private let store: any PreferenceStoring

    init(store: any PreferenceStoring) {
        self.store = store
    }

    func load() {
        enqueue { await self.read() }
    }

    func setMoodFollows(_ follows: Bool) {
        enqueue {
            var changed = self.current
            changed.moodFollowsMac = follows
            do {
                try await self.store.save(changed)
                self.current = changed
                self.message = nil
                // A file that could be written to is no longer one that cannot be read.
                self.notice = nil
            } catch {
                self.message = "I could not save that, so nothing was changed."
            }
        }
    }

    func setKeepHistory(_ keep: Bool) {
        enqueue {
            var changed = self.current
            changed.keepHistory = keep
            do {
                try await self.store.save(changed)
                self.current = changed
                self.message = nil
                self.notice = nil
            } catch {
                self.message = "I could not save that, so nothing was changed."
            }
        }
    }

    func setBackground(_ change: @escaping @Sendable (inout BackgroundChoices) -> Void) {
        enqueue {
            var changed = self.current
            change(&changed.background)
            do {
                try await self.store.save(changed)
                self.current = changed
                self.message = nil
                self.notice = nil
            } catch {
                self.message = "I could not save that, so nothing was changed."
            }
        }
    }

    func dismissMessage() {
        message = nil
    }

    func wait() async {
        await pending?.value
    }

    private func read() async {
        do {
            current = try await store.load()
            notice = nil
        } catch {
            current = Preferences()
            notice = "Your saved choices could not be read. The usual ones are in use."
        }
    }

    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        let previous = pending
        pending = Task {
            await previous?.value
            await work()
        }
    }
}
