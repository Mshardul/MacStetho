import Foundation
import MacStethoCore

/// Reads the full real process list. Checked by hand, never by tests.
///
/// Two readings `gap` apart give each process its share of a core. Processes of other users, and ones that
/// refuse their figures, stay in the list with those figures nil. Only the parent's executable name is read
/// to tell the starter, never a path.
public struct SystemProcessInventory: ProcessInventory {
    /// A reader of this Mac's processes.
    public init() {}

    /// At most `limit` processes, most memory first, with `totalFound` counting all of them.
    ///
    /// A failed first reading throws `ReadError`. If the second reading fails, the figures that need two
    /// readings are nil. Cancellation ends the read with `CancellationError`.
    public func inventory(limit: Int, gap: Duration) async throws -> ProcessInventorySnapshot {
        let clock = ContinuousClock()
        let first = try ProcessListing.entries()
        let firstInstant = clock.now
        let firstDate = Date()
        try Task.checkCancellation()
        try await Task.sleep(for: gap)
        try Task.checkCancellation()
        let second = try? ProcessListing.entries()
        let seconds = Self.seconds(clock.now - firstInstant)
        let latest = second ?? first
        let shares = Self.shares(
            from: first, to: second, seconds: seconds, earlierTakenAt: firstDate)
        let kept = latest.sorted(by: Self.busierFirst).prefix(max(limit, 0))
        var parentNames: [Int32: String?] = [:]
        let processes = kept.map { entry in
            InventoryProcess(
                id: entry.id, name: entry.name, owner: entry.owner, isSystem: entry.isSystem,
                starter: Self.starter(of: entry.id, names: &parentNames), startedAt: entry.startedAt,
                processorPercent: entry.snapshot.flatMap { shares[Self.key($0)] },
                memoryBytes: entry.memoryBytes,
                listeningPorts: entry.snapshot == nil ? nil : LibProc.readableListeningPorts(entry.id))
        }
        return ProcessInventorySnapshot(processes: processes, totalFound: latest.count, takenAt: Date())
    }

    /// Most memory first, then those without a figure, then by number so the order is steady.
    private static func busierFirst(_ left: ProcessEntry, _ right: ProcessEntry) -> Bool {
        switch (left.memoryBytes, right.memoryBytes) {
        case (let leftBytes?, let rightBytes?) where leftBytes != rightBytes: leftBytes > rightBytes
        case (.some, nil): true
        case (nil, .some): false
        default: left.id < right.id
        }
    }

    /// Each process's share of a core between the readings, by number and start time.
    private static func shares(
        from first: [ProcessEntry], to second: [ProcessEntry]?, seconds: Double, earlierTakenAt: Date
    ) -> [ProcessKey: Double] {
        guard let second else { return [:] }
        let found = ProcessorShare.shares(
            from: first.compactMap(\.snapshot), to: second.compactMap(\.snapshot), seconds: seconds,
            earlierTakenAt: earlierTakenAt)
        return Dictionary(found.map { (key($0.process), $0.percent) }, uniquingKeysWith: { kept, _ in kept })
    }

    /// The process that launched `id`: launchd for parent 1, else the parent's executable name.
    private static func starter(of id: Int32, names: inout [Int32: String?]) -> ProcessStarter {
        guard let parent = LibProc.parentID(id) else { return .unknown }
        if parent == 1 { return .launchd }
        if names[parent] == nil { names[parent] = .some(ProcessListing.executableName(parent)) }
        guard let name = names[parent] ?? nil else { return .unknown }
        return .process(name: name)
    }

    private static func key(_ process: ProcessSnapshot) -> ProcessKey {
        ProcessKey(id: process.id, startedAt: process.startedAt)
    }

    private static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

/// One process across readings: its number and start time together.
private struct ProcessKey: Hashable {
    let id: Int32
    let startedAt: Date
}
