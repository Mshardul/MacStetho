/// The two free-space limits in one unit.
public struct Thresholds: Codable, Equatable, Sendable {
    /// Below this, the disk needs attention.
    public let needsAttention: Double
    /// Below this, the problem is serious.
    public let serious: Double

    /// The two limits.
    public init(needsAttention: Double, serious: Double) {
        self.needsAttention = needsAttention
        self.serious = serious
    }

    private var isOrdered: Bool {
        needsAttention.isFinite && serious >= 0 && serious < needsAttention
    }

    fileprivate func isValid(upTo maximum: Double) -> Bool {
        isOrdered && needsAttention <= maximum
    }
}

/// Free-space limits, in gigabytes, percent of the disk, or both.
public struct DiskSpaceLimits: Codable, Equatable, Sendable {
    /// Limits in gigabytes.
    public let gigabytes: Thresholds?
    /// Limits in percent of the disk's size.
    public let percent: Thresholds?

    /// Limits in either unit or both.
    public init(gigabytes: Thresholds? = nil, percent: Thresholds? = nil) {
        self.gigabytes = gigabytes
        self.percent = percent
    }

    /// The limits used until the user changes them.
    public static let `default` = DiskSpaceLimits(gigabytes: Thresholds(needsAttention: 30, serious: 10))

    /// Whether there is a limit at all, and each has "serious" below "needs attention".
    public var isValid: Bool {
        (gigabytes != nil || percent != nil)
            && (gigabytes?.isValid(upTo: .greatestFiniteMagnitude) ?? true)
            && (percent?.isValid(upTo: 100) ?? true)
    }
}
