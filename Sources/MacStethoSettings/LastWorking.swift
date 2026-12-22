/// The limits to fall back to when the file holds limits that make no sense.
public struct LastWorking: Sendable {
    /// Disk space limits.
    public var diskSpace: DiskSpaceLimits
    /// Processor limits.
    public var processor: ProcessorLimits
    /// Process list limits.
    public var processes: ProcessesLimits
    /// Memory limits.
    public var memory: MemoryLimits
    /// Battery limits.
    public var battery: BatteryLimits
    /// Network limits.
    public var network: NetworkLimits
    /// History limits.
    public var history: HistoryLimits
    /// Background collector limits.
    public var background: BackgroundLimits

    /// The last working limits of each check.
    public init(
        diskSpace: DiskSpaceLimits = .default,
        processor: ProcessorLimits = .default,
        processes: ProcessesLimits = .default,
        memory: MemoryLimits = .default,
        battery: BatteryLimits = .default,
        network: NetworkLimits = .default,
        history: HistoryLimits = .default,
        background: BackgroundLimits = .default
    ) {
        self.diskSpace = diskSpace
        self.processor = processor
        self.processes = processes
        self.memory = memory
        self.battery = battery
        self.network = network
        self.history = history
        self.background = background
    }

    /// The limits of a user who changed nothing.
    public static let `default` = LastWorking()
}
