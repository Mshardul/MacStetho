import MacStethoCore

extension DiskSpaceLimits {
    private static let bytesPerGigabyte = 1_000_000_000.0

    /// How low free space is: serious, needs attention, or nil when it is fine. One meaning for the check, the
    /// background collector and the menu bar panel.
    public func level(freeBytes: Int64, totalBytes: Int64) -> Level? {
        if isBelow(freeBytes, totalBytes, \.serious) { return .serious }
        if isBelow(freeBytes, totalBytes, \.needsAttention) { return .needsAttention }
        return nil
    }

    private func isBelow(_ freeBytes: Int64, _ totalBytes: Int64, _ limit: KeyPath<Thresholds, Double>) -> Bool {
        let free = Double(freeBytes)
        if let gigabytes, free < gigabytes[keyPath: limit] * Self.bytesPerGigabyte { return true }
        if let percent, free * 100 < percent[keyPath: limit] * Double(totalBytes) { return true }
        return false
    }
}
