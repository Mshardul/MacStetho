import Foundation
import MacStethoCore
import MacStethoSettings
import Observation

/// Holds the one reading of the process list while the Processes page is open.
/// Leaving the page drops it, and a reading that ends after that is thrown away.
@MainActor @Observable
final class ProcessesKeeper {
    /// The last reading, or nil before the first one ends and after the page is left.
    private(set) var snapshot: ProcessInventorySnapshot?
    /// Where the reading is.
    private(set) var phase = ProcessesPhase.notRead

    @ObservationIgnored private var task: Task<Void, Never>?
    /// Goes up on each read and each release, so late news from an older read is dropped.
    @ObservationIgnored private var readNumber = 0
    private let inventory: any ProcessInventory

    init(inventory: any ProcessInventory) {
        self.inventory = inventory
    }

    /// Reads the list, replacing a reading that is still going. `whenRead` runs once on the main actor with the
    /// reading, or with nil when it could not be read. It does not run for a reading dropped by `release`.
    func read(
        limits: ProcessesLimits, whenRead: @escaping @MainActor (ProcessInventorySnapshot?) -> Void = { _ in }
    ) {
        task?.cancel()
        readNumber += 1
        let number = readNumber
        phase = .reading
        let reader = inventory
        task = Task {
            let outcome: Result<ProcessInventorySnapshot, ReadError>
            do {
                let gap = Duration.milliseconds(limits.gapMilliseconds)
                outcome = .success(try await reader.inventory(limit: limits.maxRows, gap: gap))
            } catch let error as ReadError {
                outcome = .failure(error)
            } catch {
                outcome = .failure(.unavailable)
            }
            guard !Task.isCancelled, number == readNumber else { return }
            finish(outcome, whenRead: whenRead)
        }
    }

    /// Lets go of the list: the page was left or the window closed.
    func release() {
        // The task is kept so `wait` still returns only once it has ended; its late result is dropped.
        task?.cancel()
        readNumber += 1
        snapshot = nil
        phase = .notRead
    }

    /// Returns when no reading is going.
    func wait() async {
        await task?.value
    }

    private func finish(
        _ outcome: Result<ProcessInventorySnapshot, ReadError>, whenRead: (ProcessInventorySnapshot?) -> Void
    ) {
        switch outcome {
        case .success(let found):
            snapshot = found
            phase = .ready
            whenRead(found)
        case .failure(let error):
            snapshot = nil
            phase = .failed(error == .permissionDenied ? .permissionDenied : .unavailable)
            whenRead(nil)
        }
    }
}

/// The reader used when none is given: it can read nothing.
public struct NoInventory: ProcessInventory {
    /// A reader that always fails.
    public init() {}

    /// Always throws `ReadError.unavailable`.
    public func inventory(limit: Int, gap: Duration) async throws -> ProcessInventorySnapshot {
        throw ReadError.unavailable
    }
}
