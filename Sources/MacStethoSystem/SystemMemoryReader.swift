import Foundation
import MacStethoCore

/// Reads the real memory figures and the processes holding most memory. Checked by hand, never by tests.
public struct SystemMemoryReader: MemoryReading {
    /// A reader of this Mac's memory.
    public init() {}

    /// Installed and used memory, swap, the pressure level and the 40 processes holding most memory.
    public func memory() async throws -> MemoryFacts {
        let used = try MemoryStatistics.usedBytes()
        let swap = try MemoryStatistics.swap()
        let pressure = try MemoryStatistics.pressure()
        let busiest = try ProcessListing.busiestByMemory()
        return MemoryFacts(
            totalBytes: Int64(clamping: ProcessInfo.processInfo.physicalMemory), usedBytes: used,
            swapUsedBytes: swap.used, swapTotalBytes: swap.total, pressure: pressure, busiest: busiest,
            takenAt: Date())
    }
}
