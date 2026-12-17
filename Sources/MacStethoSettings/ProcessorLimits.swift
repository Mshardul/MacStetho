/// The limits of the processor check.
public struct ProcessorLimits: Codable, Equatable, Sendable {
    /// A process is "high" at or above this share of one core.
    public let highPercent: Double
    /// How many samples to take.
    public let samples: Int
    /// The time between two samples, in milliseconds.
    public let spacingMilliseconds: Int
    /// A leftover helper counts only at or above this share of one core.
    public let leftoverFloorPercent: Double

    /// The limits, each in its own unit.
    public init(highPercent: Double, samples: Int, spacingMilliseconds: Int, leftoverFloorPercent: Double) {
        self.highPercent = highPercent
        self.samples = samples
        self.spacingMilliseconds = spacingMilliseconds
        self.leftoverFloorPercent = leftoverFloorPercent
    }

    /// The limits used until the user changes them.
    public static let `default` = ProcessorLimits(
        highPercent: 90, samples: 5, spacingMilliseconds: 1000, leftoverFloorPercent: 10)

    /// Whether every limit is inside its range and the floor is not above "high".
    public var isValid: Bool {
        (1...100).contains(highPercent)
            && (3...20).contains(samples)
            && (100...10_000).contains(spacingMilliseconds)
            && leftoverFloorPercent >= 1
            && leftoverFloorPercent <= highPercent
    }
}
