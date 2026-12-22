import Foundation
import MacStethoCore
import MacStethoSettings

/// One dot of a line: a reading at a time.
public struct TrendPoint: Equatable, Sendable {
    /// When the checkup ran.
    public let date: Date
    /// What was read.
    public let value: Double

    /// A reading at a time.
    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

/// A reading that can be drawn as a line.
public enum TrendSeries: Sendable {
    /// Whole-Mac processor use, as a percent.
    case processorUse
    /// Memory in use, in bytes.
    case memoryUsed
    /// Swap in use, in bytes.
    case swapUsed
    /// Battery capacity compared with when new, in percent.
    case batteryCapacity
    /// Battery charge, in percent.
    case batteryCharge
    /// Whole-Mac traffic rate, receive plus send, in bytes per second.
    case networkTrafficRate

    fileprivate var key: (check: String, name: String) {
        switch self {
        case .processorUse: ("processor", "wholeMacPercent")
        case .memoryUsed: ("memory", "usedBytes")
        case .swapUsed: ("memory", "swapUsedBytes")
        case .batteryCapacity: ("battery", "capacityPercent")
        case .batteryCharge: ("battery", "chargePercent")
        case .networkTrafficRate: ("network", "receiveRate")
        }
    }
}

/// Reads the saved checkups for lines and for the two trend findings.
public struct TrendReader: Sendable {
    private static let day = 86_400.0
    private static let gibibyte = 1_073_741_824.0
    private static let mebibyte = 1_048_576.0
    private static let pointsNeeded = 5
    private static let mostGrowthFindings = 3

    private let limits: HistoryLimits

    /// A reader with these limits.
    public init(limits: HistoryLimits) {
        self.limits = limits
    }

    /// The line for a reading, oldest first. A checkup that did not read it leaves a gap.
    public func series(_ series: TrendSeries, in points: [HistoryPoint]) -> [TrendPoint] {
        let ordered = points.sorted { $0.takenAt < $1.takenAt }
        if series == .networkTrafficRate {
            return ordered.compactMap { point in
                guard let receive = point.value(check: "network", name: "receiveRate"),
                    let send = point.value(check: "network", name: "sendRate")
                else { return nil }
                return TrendPoint(date: point.takenAt, value: receive + send)
            }
        }
        let key = series.key
        return ordered.compactMap { point in
            point.value(check: key.check, name: key.name).map { TrendPoint(date: point.takenAt, value: $0) }
        }
    }

    /// Whether there are enough points to draw a line.
    public func hasEnoughForGraph(_ points: [TrendPoint]) -> Bool {
        points.count >= limits.minimumPoints
    }

    /// The swap trend and steady growth, worked out from the points in the look-back days.
    public func findings(in points: [HistoryPoint], now: Date) -> [Finding] {
        let earliest = now.addingTimeInterval(-Double(limits.lookBackDays) * Self.day)
        let window = points.filter { $0.takenAt >= earliest }.sorted { $0.takenAt < $1.takenAt }
        return (swapTrend(in: window).map { [$0] } ?? []) + growth(in: window)
    }

    // MARK: Swap

    private func swapTrend(in window: [HistoryPoint]) -> Finding? {
        let swap = Self.afterLastReset(series(.swapUsed, in: window))
        guard let first = swap.first, let last = swap.last, qualifies(swap) else { return nil }
        guard first.value >= Self.gibibyte, last.value >= 2 * first.value else { return nil }
        let days = Self.days(from: first.date, to: last.date)
        return Finding(
            id: "memory.swapTrend", area: .memory, level: .needsAttention, title: "Swap is rising",
            explanation:
                "Swap went from \(String(format: "%.1f", first.value / Self.gibibyte)) to "
                + "\(Self.gigabytes(last.value)) over \(days). "
                + "Your Mac is using the disk as extra memory.",
            metrics: [
                Metric(name: "swapStartBytes", value: first.value, unit: .bytes),
                Metric(name: "swapEndBytes", value: last.value, unit: .bytes),
            ])
    }

    // MARK: Growth

    private struct Key: Hashable {
        let name: String
        let startedAt: Date
    }

    private struct Sighting {
        let date: Date
        let bytes: Int64?
        let owner: String?
    }

    private func growth(in window: [HistoryPoint]) -> [Finding] {
        var seen: [Key: [Sighting]] = [:]
        for point in window {
            for process in point.processes {
                seen[Key(name: process.name, startedAt: process.startedAt), default: []]
                    .append(Sighting(date: point.takenAt, bytes: process.bytes, owner: process.ownerName))
            }
        }
        let grown: [(finding: Finding, rise: Double)] = seen.compactMap { key, entries in
            // A missing number ends the series, so only what follows the last gap counts.
            let counted = entries.reversed().prefix { $0.bytes != nil }.reversed()
            let line = Self.afterLastReset(counted.map { TrendPoint(date: $0.date, value: Double($0.bytes ?? 0)) })
            guard let first = line.first, let last = line.last, qualifies(line) else { return nil }
            let rise = last.value - first.value
            guard rise >= Self.mebibyte * 200, last.value >= first.value * 1.2, !Self.dips(line) else { return nil }
            let owner = counted.last?.owner
            return (growthFinding(key.name, owner: owner, from: first, to: last), rise)
        }
        return grown.sorted { $0.rise > $1.rise }.prefix(Self.mostGrowthFindings).map(\.finding)
    }

    private func growthFinding(_ name: String, owner: String?, from first: TrendPoint, to last: TrendPoint) -> Finding {
        let belongs = owner.map { " It belongs to \($0)." } ?? ""
        return Finding(
            id: "memory.growth.\(name)", area: .memory, level: .needsAttention,
            title: "\(name) is using more memory",
            explanation:
                "\(name) has grown from \(Self.size(first.value)) to \(Self.size(last.value)) over "
                + "\(Self.days(from: first.date, to: last.date)).\(belongs)",
            metrics: [
                Metric(name: "startBytes", value: first.value, unit: .bytes),
                Metric(name: "endBytes", value: last.value, unit: .bytes),
            ])
    }

    // MARK: Rules shared by both

    /// Enough points over enough days to speak in trend words.
    private func qualifies(_ line: [TrendPoint]) -> Bool {
        guard line.count >= Self.pointsNeeded, let first = line.first, let last = line.last else { return false }
        return last.date.timeIntervalSince(first.date) >= Double(limits.minimumTrendDays) * Self.day
    }

    /// A restart of the Mac empties swap and every process, so a line starts again where a value
    /// falls to less than half of the one before.
    private static func afterLastReset(_ line: [TrendPoint]) -> [TrendPoint] {
        var start = 0
        for index in line.indices.dropFirst() where line[index].value < line[index - 1].value * 0.5 {
            start = index
        }
        return Array(line[start...])
    }

    /// Whether memory ever fell by more than 5% from one point to the next.
    private static func dips(_ line: [TrendPoint]) -> Bool {
        zip(line, line.dropFirst()).contains { $1.value < $0.value * 0.95 }
    }

    // MARK: Words

    private static func days(from first: Date, to last: Date) -> String {
        let count = max(Int((last.timeIntervalSince(first) / day).rounded()), 1)
        return count == 1 ? "1 day" : "\(count) days"
    }

    private static func gigabytes(_ bytes: Double) -> String {
        String(format: "%.1f GB", bytes / gibibyte)
    }

    private static func size(_ bytes: Double) -> String {
        bytes >= gibibyte ? gigabytes(bytes) : "\(Int((bytes / mebibyte).rounded())) MB"
    }
}
