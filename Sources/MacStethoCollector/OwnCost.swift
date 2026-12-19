import Foundation

/// What the app itself costs the Mac at one moment.
public struct OwnCost: Equatable, Sendable {
    /// Memory the app holds.
    public let residentBytes: Int64
    /// Processor time the app has used since it started, in seconds.
    public let processorSeconds: Double

    /// A reading of the app's own cost.
    public init(residentBytes: Int64, processorSeconds: Double) {
        self.residentBytes = residentBytes
        self.processorSeconds = processorSeconds
    }
}

/// Reads what the app itself costs. It describes MacStetho only, never the user's Mac.
public protocol OwnCostReader: Sendable {
    /// The cost now.
    func read() -> OwnCost
}

/// Watches the app's own cost against its budget, so the collector can back off before it becomes a load.
struct Governor {
    /// The hard limits of the design doc for the window-closed app.
    static let memoryLimitBytes: Int64 = 100 * 1_048_576
    static let processorLimitPercent = 1.0

    private static let window: TimeInterval = 600
    private static let hour: TimeInterval = 3_600
    private static let shortest: TimeInterval = 120

    private var readings: [(at: Date, cost: OwnCost)] = []

    /// Takes in a reading and forgets what is older than an hour.
    mutating func note(_ cost: OwnCost, at now: Date) {
        readings.append((now, cost))
        readings.removeAll { now.timeIntervalSince($0.at) > Self.hour }
    }

    /// Whether the average over the last ten minutes, or the memory held now, is over the hard limit.
    var isOverBudget: Bool {
        guard let latest = readings.last else { return false }
        if latest.cost.residentBytes > Self.memoryLimitBytes { return true }
        return (average(over: Self.window) ?? 0) > Self.processorLimitPercent
    }

    /// The memory held at the last reading.
    var residentBytes: Int64? { readings.last?.cost.residentBytes }

    /// The average processor use of the app over the last hour, in percent of one core.
    var lastHourPercent: Double? { average(over: Self.hour) }

    private func average(over span: TimeInterval) -> Double? {
        guard let latest = readings.last,
            let oldest = readings.first(where: { latest.at.timeIntervalSince($0.at) <= span })
        else { return nil }
        let elapsed = latest.at.timeIntervalSince(oldest.at)
        guard elapsed >= Self.shortest else { return nil }
        return max(latest.cost.processorSeconds - oldest.cost.processorSeconds, 0) / elapsed * 100
    }
}
