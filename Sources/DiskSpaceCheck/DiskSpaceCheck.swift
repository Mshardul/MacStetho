import MacStethoCore
import MacStethoSettings

/// Warns when the startup disk is running out of space.
public struct DiskSpaceCheck: Check {
    private static let bytesPerGigabyte = 1_000_000_000.0

    private let reader: any DiskSpaceReading
    private let limits: DiskSpaceLimits

    /// Stable identity of the check.
    public let id = "diskSpace"
    /// The part of the Mac it looks at.
    public let area = Area.disk

    /// A check that reads through `reader` and warns below `limits`.
    public init(reader: any DiskSpaceReading, limits: DiskSpaceLimits) {
        self.reader = reader
        self.limits = limits
    }

    /// Reads the startup disk. Refuses senseless limits and figures that cannot be true.
    public func collect() async throws -> DiskSpace {
        guard limits.isValid else { throw ReadError.unavailable }
        let space = try await reader.startupDiskSpace()
        guard space.totalBytes > 0, (0...space.totalBytes).contains(space.freeBytes) else {
            throw ReadError.unavailable
        }
        return space
    }

    /// At most one finding, at the most serious level reached.
    public func judge(_ space: DiskSpace) -> [Finding] {
        guard let level = level(of: space) else { return [] }
        let finding = Finding(
            id: "diskSpace.startupDisk", area: area, level: level, explanation: explanation(for: level),
            metrics: readings(space))
        return [finding]
    }

    /// The free and total space.
    public func readings(_ space: DiskSpace) -> [Metric] {
        [
            Metric(name: "freeBytes", value: Double(space.freeBytes), unit: .bytes, isShareable: true),
            Metric(name: "totalBytes", value: Double(space.totalBytes), unit: .bytes, isShareable: true),
        ]
    }

    private func level(of space: DiskSpace) -> Level? {
        if isBelow(space, \.serious) { return .serious }
        if isBelow(space, \.needsAttention) { return .needsAttention }
        return nil
    }

    private func isBelow(_ space: DiskSpace, _ limit: KeyPath<Thresholds, Double>) -> Bool {
        let free = Double(space.freeBytes)
        if let gigabytes = limits.gigabytes, free < gigabytes[keyPath: limit] * Self.bytesPerGigabyte {
            return true
        }
        if let percent = limits.percent, free * 100 < percent[keyPath: limit] * Double(space.totalBytes) {
            return true
        }
        return false
    }

    private func explanation(for level: Level) -> String {
        switch level {
        case .serious:
            "The startup disk is almost full. macOS may be unable to update, and apps may fail to save."
        case .needsAttention:
            "The startup disk is running low on space. Updates and large files need room."
        }
    }
}
