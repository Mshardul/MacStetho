/// The limits of the network check and page.
public struct NetworkLimits: Codable, Equatable, Sendable {
    /// Megabytes a leftover helper must move while its app was closed before a finding.
    public let leftoverFloorMegabytes: Int
    /// How many rate samples to take.
    public let rateSamples: Int
    /// The time between two rate samples, in milliseconds.
    public let rateSpacingMilliseconds: Int
    /// Seconds to wait for `nettop` before giving up.
    public let nettopTimeoutSeconds: Int

    /// The limits, each in its own unit.
    public init(
        leftoverFloorMegabytes: Int, rateSamples: Int, rateSpacingMilliseconds: Int, nettopTimeoutSeconds: Int
    ) {
        self.leftoverFloorMegabytes = leftoverFloorMegabytes
        self.rateSamples = rateSamples
        self.rateSpacingMilliseconds = rateSpacingMilliseconds
        self.nettopTimeoutSeconds = nettopTimeoutSeconds
    }

    /// The limits used until the user changes them.
    public static let `default` = NetworkLimits(
        leftoverFloorMegabytes: 50, rateSamples: 2, rateSpacingMilliseconds: 1000, nettopTimeoutSeconds: 8)

    /// Whether every limit is inside its range.
    public var isValid: Bool {
        (1...10_000).contains(leftoverFloorMegabytes)
            && (2...5).contains(rateSamples)
            && (1000...2000).contains(rateSpacingMilliseconds)
            && (3...20).contains(nettopTimeoutSeconds)
    }
}
