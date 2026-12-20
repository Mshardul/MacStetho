/// The limits of the battery check and page.
public struct BatteryLimits: Codable, Equatable, Sendable {
    /// Capacity under this percent needs attention.
    public let capacityAttentionPercent: Int
    /// Minutes an app must hold sleep before a finding.
    public let sleepHoldMinutes: Int
    /// A Bluetooth device at or below this percent is marked charge soon.
    public let bluetoothChargeSoonPercent: Int
    /// How many energy samples to take.
    public let energySamples: Int
    /// The time between two energy samples, in milliseconds.
    public let energySpacingMilliseconds: Int

    /// The limits, each in its own unit.
    public init(
        capacityAttentionPercent: Int, sleepHoldMinutes: Int, bluetoothChargeSoonPercent: Int, energySamples: Int,
        energySpacingMilliseconds: Int
    ) {
        self.capacityAttentionPercent = capacityAttentionPercent
        self.sleepHoldMinutes = sleepHoldMinutes
        self.bluetoothChargeSoonPercent = bluetoothChargeSoonPercent
        self.energySamples = energySamples
        self.energySpacingMilliseconds = energySpacingMilliseconds
    }

    /// The limits used until the user changes them.
    public static let `default` = BatteryLimits(
        capacityAttentionPercent: 80, sleepHoldMinutes: 30, bluetoothChargeSoonPercent: 20, energySamples: 2,
        energySpacingMilliseconds: 1000)

    /// Whether every limit is inside its range.
    public var isValid: Bool {
        (50...95).contains(capacityAttentionPercent)
            && (5...240).contains(sleepHoldMinutes)
            && (5...50).contains(bluetoothChargeSoonPercent)
            && (2...5).contains(energySamples)
            && (1000...2000).contains(energySpacingMilliseconds)
    }
}
