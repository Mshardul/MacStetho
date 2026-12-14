/// What kind of Mac this is. Holds nothing that tells one Mac from another of its kind.
public struct Machine: Equatable, Sendable {
    /// The chip's name.
    public let chip: String
    /// Installed memory.
    public let memoryBytes: Int64

    /// A kind of Mac.
    public init(chip: String, memoryBytes: Int64) {
        self.chip = chip
        self.memoryBytes = memoryBytes
    }
}

/// Reads the chip and memory size.
public protocol MachineReading: Sendable {
    /// The chip and memory size of this Mac.
    func machine() async throws -> Machine
}
