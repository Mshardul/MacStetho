import Foundation

/// The process that launched another, as far as its executable name tells.
public enum ProcessStarter: Equatable, Sendable {
    /// Started with the Mac or the login.
    case launchd
    /// Started by another process, named by its executable's name only, never a path.
    case process(name: String)
    /// The starter could not be told.
    case unknown
}

/// One process in the full inventory. A figure that could not be read is `nil`, never 0.
public struct InventoryProcess: Equatable, Sendable {
    /// The process number.
    public let id: Int32
    /// The executable's name only, never a path.
    public let name: String
    /// The app it belongs to.
    public let owner: OwnerApp
    /// Whether it is part of macOS.
    public let isSystem: Bool
    /// The process that launched it.
    public let starter: ProcessStarter
    /// When the process started, or nil when it could not be read.
    public let startedAt: Date?
    /// Processor use, as a percent of one core, between the two readings. Nil when it could not be told.
    public let processorPercent: Double?
    /// Memory it holds. Nil when it could not be read.
    public let memoryBytes: Int64?
    /// Ports it listens on. Nil when they could not be read.
    public let listeningPorts: [Int]?

    /// The process number and start time together, so a reused number is a different process.
    public var key: String {
        "\(id)-\(Int(startedAt?.timeIntervalSince1970 ?? 0))"
    }

    /// One process in the inventory.
    public init(
        id: Int32, name: String, owner: OwnerApp, isSystem: Bool, starter: ProcessStarter, startedAt: Date?,
        processorPercent: Double?, memoryBytes: Int64?, listeningPorts: [Int]?
    ) {
        self.id = id
        self.name = name
        self.owner = owner
        self.isSystem = isSystem
        self.starter = starter
        self.startedAt = startedAt
        self.processorPercent = processorPercent
        self.memoryBytes = memoryBytes
        self.listeningPorts = listeningPorts
    }
}

/// Every process the Mac let the app see, up to a limit.
public struct ProcessInventorySnapshot: Equatable, Sendable {
    /// The processes kept, at most the limit asked for, busiest by memory first.
    public let processes: [InventoryProcess]
    /// How many processes were found before the limit was applied.
    public let totalFound: Int
    /// When the reading ended.
    public let takenAt: Date

    /// The kept processes, how many were found and when.
    public init(processes: [InventoryProcess], totalFound: Int, takenAt: Date) {
        self.processes = processes
        self.totalFound = totalFound
        self.takenAt = takenAt
    }
}

/// Reads the full process list.
public protocol ProcessInventory: Sendable {
    /// Every process the Mac lets the app see, from two readings `gap` apart, at most `limit` of them,
    /// busiest by memory first. Throws `ReadError`.
    func inventory(limit: Int, gap: Duration) async throws -> ProcessInventorySnapshot
}
