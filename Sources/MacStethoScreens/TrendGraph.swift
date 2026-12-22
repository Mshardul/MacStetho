import Foundation
import MacStethoHistory
import MacStethoSettings

/// A line chart of saved checkups, as plain values. The frame is always drawn. Without enough
/// checkups there are no dots, and `emptyMessage` says why.
public struct TrendGraph: Equatable, Sendable {
    /// One reading at a time.
    public struct Dot: Equatable, Sendable {
        /// When the checkup ran.
        public let date: Date
        /// The height of the dot, from 0 to 1 of the line's height.
        public let fraction: Double

        /// A dot.
        public init(date: Date, fraction: Double) {
            self.date = date
            self.fraction = fraction
        }
    }

    /// What the chart shows, as "Memory used, from saved checkups".
    public let title: String
    /// Five values, top to bottom, with a grid line at each.
    public let yLabels: [String]
    /// The line. Empty below the minimum number of checkups.
    public let dots: [Dot]
    /// Drawn over the empty chart, if there is no line.
    public let emptyMessage: String?
    /// The time zone the time labels are said in.
    public let timeZone: TimeZone

    /// A chart from its parts.
    public init(
        title: String, yLabels: [String], dots: [Dot], emptyMessage: String?, timeZone: TimeZone = .current
    ) {
        self.title = title
        self.yLabels = yLabels
        self.dots = dots
        self.emptyMessage = emptyMessage
        self.timeZone = timeZone
    }

    /// The chart for Processor use over the saved checkups.
    static func processor(points: [HistoryPoint], limits: HistoryLimits, timeZone: TimeZone = .current) -> TrendGraph {
        let plan = Plan(
            title: "Processor use, from saved checkups", series: .processorUse, axis: .percent, timeZone: timeZone)
        return build(plan, points: points, limits: limits)
    }

    /// The chart for battery capacity over the saved checkups.
    static func batteryCapacity(
        points: [HistoryPoint], limits: HistoryLimits, timeZone: TimeZone = .current
    ) -> TrendGraph {
        let plan = Plan(
            title: "Capacity, from saved checkups", series: .batteryCapacity, axis: .percent, timeZone: timeZone)
        return build(plan, points: points, limits: limits)
    }

    /// The chart for battery charge since local midnight.
    static func batteryChargeToday(
        points: [HistoryPoint], limits: HistoryLimits, now: Date, timeZone: TimeZone = .current
    ) -> TrendGraph {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let start = calendar.startOfDay(for: now)
        let today = points.filter { $0.takenAt >= start }
        let plan = Plan(
            title: "Charge today, from saved checkups", series: .batteryCharge, axis: .percent, timeZone: timeZone)
        return build(plan, points: today, limits: limits)
    }

    /// The chart for whole-Mac traffic rate over the saved checkups.
    static func network(points: [HistoryPoint], limits: HistoryLimits, timeZone: TimeZone = .current) -> TrendGraph {
        let reader = TrendReader(limits: limits)
        let line = reader.series(.networkTrafficRate, in: points)
        let plan = Plan(
            title: "Traffic, from saved checkups", series: .networkTrafficRate,
            axis: .rate(highest: line.map(\.value).max()), timeZone: timeZone)
        return build(plan, points: points, limits: limits)
    }

    /// The chart for memory used over the saved checkups.
    static func memory(points: [HistoryPoint], limits: HistoryLimits, timeZone: TimeZone = .current) -> TrendGraph {
        let reader = TrendReader(limits: limits)
        let line = reader.series(.memoryUsed, in: points)
        let plan = Plan(
            title: "Memory used, from saved checkups", series: .memoryUsed,
            axis: .memory(highest: line.map(\.value).max()), timeZone: timeZone)
        return build(plan, points: points, limits: limits)
    }

    /// This chart with another message over it, if it has no line to draw.
    func saying(_ message: String?) -> TrendGraph {
        guard dots.isEmpty, let message else { return self }
        return TrendGraph(title: title, yLabels: yLabels, dots: dots, emptyMessage: message, timeZone: timeZone)
    }

    /// Times along the bottom, spread over the line. The window asks for one for about every 90 points of width.
    public func timeLabels(count: Int) -> [String] {
        guard let first = dots.first?.date, let last = dots.last?.date, count > 0 else { return [] }
        let span = last.timeIntervalSince(first)
        let pattern = span < 7 * 86_400 ? "EEE HH:mm" : "MMM d"
        guard count > 1, span > 0 else { return [Format.date(last, pattern, in: timeZone)] }
        return (0..<count).map { index in
            let date = first.addingTimeInterval(span * Double(index) / Double(count - 1))
            return Format.date(date, pattern, in: timeZone)
        }
    }

    /// What one chart draws.
    private struct Plan {
        let title: String
        let series: TrendSeries
        let axis: Axis
        let timeZone: TimeZone
    }

    private static func build(_ plan: Plan, points: [HistoryPoint], limits: HistoryLimits) -> TrendGraph {
        let reader = TrendReader(limits: limits)
        let line = reader.series(plan.series, in: points)
        let enough = reader.hasEnoughForGraph(line)
        let dots = enough ? line.map { Dot(date: $0.date, fraction: plan.axis.fraction($0.value)) } : []
        let message =
            enough ? nil : "I need at least \(limits.minimumPoints) checkups to draw this. I have \(line.count)."
        return TrendGraph(
            title: plan.title, yLabels: plan.axis.labels, dots: dots, emptyMessage: message, timeZone: plan.timeZone)
    }

    /// The numbers down the left side, and how high a value stands against them.
    private struct Axis {
        let labels: [String]
        let top: Double

        func fraction(_ value: Double) -> Double {
            min(max(value / top, 0), 1)
        }

        static let percent = Axis(labels: ["100%", "75%", "50%", "25%", "0%"], top: 100)

        /// Memory in GB, up to the next multiple of 4 above the highest reading, and at least 4.
        static func memory(highest: Double?) -> Axis {
            let gibibyte = 1_073_741_824.0
            let steps = max(1, Int(((highest ?? 0) / gibibyte / 4).rounded(.up)))
            let top = steps * 4
            let labels = (0...4).map { index in
                index == 4 ? "0" : "\(top - index * top / 4) GB"
            }
            return Axis(labels: labels, top: Double(top) * gibibyte)
        }

        /// Traffic rate in MB/s, up to the next whole MB/s above the highest reading, and at least 1.
        static func rate(highest: Double?) -> Axis {
            let megabyte = 1_000_000.0
            let top = max(1, Int(((highest ?? 0) / megabyte).rounded(.up)))
            let labels = (0...4).map { index in
                index == 4 ? "0" : "\(top - index * top / 4) MB/s"
            }
            return Axis(labels: labels, top: Double(top) * megabyte)
        }
    }
}
