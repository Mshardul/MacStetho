/// The limits of the background collector.
public struct BackgroundLimits: Codable, Equatable, Sendable {
    /// Seconds between samples while the panel is open or a problem is being tracked.
    public let fastSeconds: Int
    /// Seconds between samples on power.
    public let normalSeconds: Int
    /// Seconds between samples on battery, in Low Power Mode or under thermal pressure.
    public let slowSeconds: Int
    /// Minutes between process reads, which find a stuck app.
    public let processReadMinutes: Int
    /// Minutes between points saved to the history.
    public let historyMinutes: Int
    /// Minutes a disk problem must last before it is an alert.
    public let diskLastsMinutes: Int
    /// Minutes a stuck app must last before it is an alert.
    public let stuckLastsMinutes: Int
    /// Minutes between reads of the startup list.
    public let startupReadMinutes: Int

    /// The limits, each in its own unit.
    public init(
        fastSeconds: Int,
        normalSeconds: Int,
        slowSeconds: Int,
        processReadMinutes: Int,
        historyMinutes: Int,
        diskLastsMinutes: Int,
        stuckLastsMinutes: Int,
        startupReadMinutes: Int = 15
    ) {
        self.fastSeconds = fastSeconds
        self.normalSeconds = normalSeconds
        self.slowSeconds = slowSeconds
        self.processReadMinutes = processReadMinutes
        self.historyMinutes = historyMinutes
        self.diskLastsMinutes = diskLastsMinutes
        self.stuckLastsMinutes = stuckLastsMinutes
        self.startupReadMinutes = startupReadMinutes
    }

    /// The limits used until the user changes them.
    public static let `default` = BackgroundLimits(
        fastSeconds: 15, normalSeconds: 60, slowSeconds: 300, processReadMinutes: 5, historyMinutes: 15,
        diskLastsMinutes: 10, stuckLastsMinutes: 20, startupReadMinutes: 15)

    /// Whether every limit is in its range and the intervals go from fast to slow.
    public var isValid: Bool {
        (5...60).contains(fastSeconds) && (30...300).contains(normalSeconds)
            && (120...1800).contains(slowSeconds) && fastSeconds <= normalSeconds && normalSeconds <= slowSeconds
            && (1...30).contains(processReadMinutes) && (5...120).contains(historyMinutes)
            && (1...60).contains(diskLastsMinutes) && (5...120).contains(stuckLastsMinutes)
            && (5...120).contains(startupReadMinutes)
    }
}
