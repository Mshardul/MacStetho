import Foundation

/// The app a process belongs to, as far as it can be told.
public enum OwnerApp: Equatable, Sendable, Codable {
    /// A helper inside an app bundle, and whether that app is open.
    case app(name: String, isRunning: Bool)
    /// Not part of any app.
    case none
    /// It could not be told.
    case unknown
}

/// One process, as seen in one sample.
public struct ProcessReading: Equatable, Sendable {
    /// The process number.
    public let id: Int32
    /// When the process started.
    public let startedAt: Date
    /// The executable's name only, never a path.
    public let name: String
    /// The app it belongs to.
    public let owner: OwnerApp
    /// Whether it is part of macOS.
    public let isSystem: Bool
    /// Processor use, as a percent of one core, in this sample.
    public let processorPercent: Double
    /// Total processor time used since it started.
    public let cpuSeconds: Double
    /// Memory it holds.
    public let memoryBytes: Int64
    /// Ports it listens on.
    public let listeningPorts: [Int]

    /// One process in one sample.
    public init(
        id: Int32, startedAt: Date, name: String, owner: OwnerApp, isSystem: Bool,
        processorPercent: Double, cpuSeconds: Double, memoryBytes: Int64, listeningPorts: [Int]
    ) {
        self.id = id
        self.startedAt = startedAt
        self.name = name
        self.owner = owner
        self.isSystem = isSystem
        self.processorPercent = processorPercent
        self.cpuSeconds = cpuSeconds
        self.memoryBytes = memoryBytes
        self.listeningPorts = listeningPorts
    }
}

/// Several samples of the process list, taken one after another.
public struct ProcessSamples: Equatable, Sendable {
    /// One list of processes for each sample, oldest first.
    public let samples: [[ProcessReading]]
    /// How many processor cores the Mac has.
    public let coreCount: Int
    /// When sampling ended.
    public let takenAt: Date

    /// Samples with the core count and the time they ended.
    public init(samples: [[ProcessReading]], coreCount: Int, takenAt: Date) {
        self.samples = samples
        self.coreCount = coreCount
        self.takenAt = takenAt
    }
}

/// How hard the system says memory is pressed.
public enum MemoryPressure: String, Sendable {
    case normal, warning, critical
}

/// What memory looks like at one moment.
public struct MemoryFacts: Equatable, Sendable {
    /// Installed memory.
    public let totalBytes: Int64
    /// Memory in use.
    public let usedBytes: Int64
    /// Swap in use.
    public let swapUsedBytes: Int64
    /// Swap that exists.
    public let swapTotalBytes: Int64
    /// How hard memory is pressed.
    public let pressure: MemoryPressure
    /// The processes holding most memory, at most 40, biggest first.
    public let busiest: [ProcessReading]
    /// When memory was read.
    public let takenAt: Date

    /// Memory facts at one moment.
    public init(
        totalBytes: Int64, usedBytes: Int64, swapUsedBytes: Int64, swapTotalBytes: Int64,
        pressure: MemoryPressure, busiest: [ProcessReading], takenAt: Date
    ) {
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.swapUsedBytes = swapUsedBytes
        self.swapTotalBytes = swapTotalBytes
        self.pressure = pressure
        self.busiest = busiest
        self.takenAt = takenAt
    }
}

/// Samples the process list.
public protocol ProcessSampling: Sendable {
    /// Takes this many samples, this far apart.
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples
}

/// Reads memory.
public protocol MemoryReading: Sendable {
    /// Memory use now.
    func memory() async throws -> MemoryFacts
}
