/// The limits of the saved history.
public struct HistoryLimits: Codable, Equatable, Sendable {
    /// Points older than this many days are deleted.
    public let keepDays: Int
    /// The saved history is kept under this many megabytes.
    public let sizeCapMegabytes: Int
    /// How many of the busiest processes a point keeps.
    public let processesPerPoint: Int
    /// A graph needs at least this many points.
    public let minimumPoints: Int
    /// Trend words need points that span at least this many days.
    public let minimumTrendDays: Int
    /// Trends look only at this many days back.
    public let lookBackDays: Int

    /// The limits, each in its own unit.
    public init(
        keepDays: Int,
        sizeCapMegabytes: Int,
        processesPerPoint: Int,
        minimumPoints: Int,
        minimumTrendDays: Int,
        lookBackDays: Int
    ) {
        self.keepDays = keepDays
        self.sizeCapMegabytes = sizeCapMegabytes
        self.processesPerPoint = processesPerPoint
        self.minimumPoints = minimumPoints
        self.minimumTrendDays = minimumTrendDays
        self.lookBackDays = lookBackDays
    }

    /// The limits used until the user changes them.
    public static let `default` = HistoryLimits(
        keepDays: 90, sizeCapMegabytes: 50, processesPerPoint: 8, minimumPoints: 3, minimumTrendDays: 2,
        lookBackDays: 7)

    /// Whether every limit is in its range and the look-back covers the days trend words need.
    public var isValid: Bool {
        (1...365).contains(keepDays) && (1...500).contains(sizeCapMegabytes)
            && (1...20).contains(processesPerPoint) && (2...50).contains(minimumPoints)
            && (1...30).contains(minimumTrendDays) && (2...90).contains(lookBackDays)
            && lookBackDays >= minimumTrendDays
    }
}
