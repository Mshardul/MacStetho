/// The limits to fall back to when the file holds limits that make no sense.
public struct LastWorking: Sendable {
    /// Disk space limits.
    public var diskSpace: DiskSpaceLimits
    /// Processor limits.
    public var processor: ProcessorLimits
    /// Memory limits.
    public var memory: MemoryLimits

    /// The last working limits of each check.
    public init(
        diskSpace: DiskSpaceLimits = .default,
        processor: ProcessorLimits = .default,
        memory: MemoryLimits = .default
    ) {
        self.diskSpace = diskSpace
        self.processor = processor
        self.memory = memory
    }

    /// The limits of a user who changed nothing.
    public static let `default` = LastWorking()
}
