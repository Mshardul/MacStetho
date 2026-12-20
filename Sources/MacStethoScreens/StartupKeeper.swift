import Foundation
import MacStethoCore
import MacStethoSettings
import Observation

/// Holds the one reading of the startup list while the Startup page is open, and does the switching.
/// Leaving the page drops everything, and a reading that ends after that is thrown away.
@MainActor @Observable
final class StartupKeeper {
    /// The last reading, or nil before the first one ends and after the page is left.
    private(set) var snapshot: StartupSnapshot?
    /// Where the reading is.
    private(set) var phase = StartupPhase.notRead
    /// What to say about the last switch, if anything.
    private(set) var message: String?
    /// Memory by executable name. Nil when the process list could not be read.
    private(set) var memory: [String: Int64?]?
    /// The item whose panel is shown.
    private(set) var picked: String?
    /// Items whose panel has been shown since the page was opened. Switching off one of them asks nothing.
    private(set) var seen: Set<String> = []
    /// The item whose switch-off is being asked about.
    private(set) var pending: String?

    @ObservationIgnored private var task: Task<Void, Never>?
    /// Goes up on each read, switch and release, so late news from an older one is dropped.
    @ObservationIgnored private var readNumber = 0
    private let reader: any StartupReading
    private let switcher: any StartupSwitching
    private let inventory: any ProcessInventory

    init(reader: any StartupReading, switcher: any StartupSwitching, inventory: any ProcessInventory) {
        self.reader = reader
        self.switcher = switcher
        self.inventory = inventory
    }

    /// What the page needs besides the reading.
    var state: StartupState {
        StartupState(memory: memory, picked: picked, pending: pending, message: message)
    }

    /// Reads the list and the running processes, replacing a reading that is still going.
    /// A process list that cannot be read leaves the memory not shown; it never stops the list.
    func read(limits: ProcessesLimits) {
        task?.cancel()
        readNumber += 1
        let number = readNumber
        phase = .reading
        message = nil
        task = Task { [reader, inventory] in
            let items: StartupSnapshot
            do {
                items = try await reader.items()
            } catch {
                guard !Task.isCancelled, number == readNumber else { return }
                phase = .failed(Self.reason(error))
                return
            }
            let running = try? await inventory.inventory(
                limit: Self.mostProcesses, gap: .milliseconds(limits.gapMilliseconds))
            guard !Task.isCancelled, number == readNumber else { return }
            snapshot = items
            memory = running.map(Self.memoryByName)
            phase = .ready
        }
    }

    /// Shows the panel for an item, or closes it, and remembers that it was seen.
    func pick(_ id: String?) {
        picked = id
        if let id { seen.insert(id) }
    }

    /// Asks about switching an item off, or stops asking.
    func ask(_ id: String?) {
        pending = id
    }

    /// Whether the app may switch this item: it is in the list and is the user's own.
    func canSwitch(_ id: String) -> Bool {
        snapshot?.items.contains { $0.id == id && $0.source == .user } == true
    }

    /// Whether switching this item off needs a question first: only when its panel was never shown.
    func needsQuestion(_ id: String) -> Bool {
        !seen.contains(id)
    }

    /// Switches a user item on or off, then reads the list again and shows what that says.
    /// An item that is not in the list, or is not the user's, is refused and nothing runs.
    func flip(id: String, isOn: Bool) {
        pending = nil
        guard canSwitch(id) else {
            message = StartupWords.switchFailed(turningOn: isOn)
            return
        }
        readNumber += 1
        let number = readNumber
        task = Task { [reader, switcher] in
            let switched: Bool
            do {
                try await switcher.setOn(isOn, itemID: id)
                switched = true
            } catch {
                switched = false
            }
            let fresh = try? await reader.items()
            guard !Task.isCancelled, number == readNumber else { return }
            guard let fresh else {
                phase = .failed(.unavailable)
                return
            }
            snapshot = fresh
            // The state shown is the one just read, never the one hoped for.
            let took = fresh.items.first { $0.id == id }?.isOn == isOn
            message = switched && took ? nil : StartupWords.switchFailed(turningOn: isOn)
        }
    }

    /// Lets go of everything: the page was left or the window closed.
    func release() {
        // The task is kept so `wait` still returns only once it has ended; its late result is dropped.
        task?.cancel()
        readNumber += 1
        snapshot = nil
        memory = nil
        phase = .notRead
        message = nil
        picked = nil
        pending = nil
        seen = []
    }

    /// Returns when no reading or switch is going.
    func wait() async {
        await task?.value
    }

    private static let mostProcesses = 5_000

    private static func reason(_ error: any Error) -> CouldNotCheckReason {
        (error as? ReadError) == .permissionDenied ? .permissionDenied : .unavailable
    }

    /// Memory summed by executable name. A name whose processes include one with a refused figure is nil.
    private static func memoryByName(_ snapshot: ProcessInventorySnapshot) -> [String: Int64?] {
        var result: [String: Int64?] = [:]
        for process in snapshot.processes {
            let known = result[process.name] ?? .some(0)
            result[process.name] = process.memoryBytes.flatMap { bytes in known.map { $0 + bytes } }
        }
        return result
    }
}

/// The readers used when none is given: they can read and switch nothing.
public struct NoStartup: StartupReading, StartupSwitching {
    /// A reader that always fails.
    public init() {}

    /// Always throws `ReadError.unavailable`.
    public func items() async throws -> StartupSnapshot {
        throw ReadError.unavailable
    }

    /// Always throws `ReadError.unavailable`.
    public func setOn(_ isOn: Bool, itemID: String) async throws {
        throw ReadError.unavailable
    }
}
