import Foundation
import MacStethoCore

/// Reads the real startup disk. Checked by hand, never by tests.
public struct SystemDiskSpaceReader: DiskSpaceReading {
    /// A reader of the startup disk.
    public init() {}

    /// Free space as Finder shows it, including space macOS can reclaim, and the disk's size.
    public func startupDiskSpace() async throws -> DiskSpace {
        let values: URLResourceValues
        do {
            values = try URL(filePath: "/").resourceValues(forKeys: [
                .volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey,
            ])
        } catch CocoaError.fileReadNoPermission {
            throw ReadError.permissionDenied
        } catch {
            throw ReadError.unavailable
        }
        guard let free = values.volumeAvailableCapacityForImportantUsage, let total = values.volumeTotalCapacity
        else { throw ReadError.unavailable }
        return DiskSpace(freeBytes: free, totalBytes: Int64(total))
    }
}
