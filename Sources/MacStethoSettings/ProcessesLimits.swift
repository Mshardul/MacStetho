/// The limits of the process list.
public struct ProcessesLimits: Codable, Equatable, Sendable {
    /// The most rows the list shows.
    public let maxRows: Int
    /// The time between the two readings, in milliseconds.
    public let gapMilliseconds: Int

    /// The limits, each in its own unit.
    public init(maxRows: Int, gapMilliseconds: Int) {
        self.maxRows = maxRows
        self.gapMilliseconds = gapMilliseconds
    }

    /// The limits used until the user changes them.
    public static let `default` = ProcessesLimits(maxRows: 1_000, gapMilliseconds: 1_000)

    /// Whether every limit is inside its range.
    public var isValid: Bool {
        (50...5_000).contains(maxRows) && (200...5_000).contains(gapMilliseconds)
    }
}
