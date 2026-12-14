import Darwin
import Foundation
import MacStethoCore

/// Reads the real chip name and memory size, and nothing else. Checked by hand, never by tests.
public struct SystemMachineReader: MachineReading {
    private static let chipName = "machdep.cpu.brand_string"

    /// A reader of this Mac's kind.
    public init() {}

    /// The chip's name and the installed memory.
    public func machine() async throws -> Machine {
        var size = 0
        guard sysctlbyname(Self.chipName, nil, &size, nil, 0) == 0, size > 0 else { throw ReadError.unavailable }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(Self.chipName, &bytes, &size, nil, 0) == 0 else { throw ReadError.unavailable }
        guard let chip = String(bytes: bytes.prefix { $0 != 0 }, encoding: .utf8) else { throw ReadError.unavailable }
        return Machine(chip: chip, memoryBytes: Int64(ProcessInfo.processInfo.physicalMemory))
    }
}
