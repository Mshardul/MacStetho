import Foundation
import MacStethoCore
import MacStethoSettings

/// Warns about processes that keep a core busy and helpers left behind by closed apps.
public struct ProcessorCheck: Check {
    private static let fewestSamples = 3
    private static let mostFindings = 5
    private static let mostRows = 15
    private static let secondsBeforeAverage = 60.0

    /// A process that crossed a limit, kept in the order the findings are shown.
    private struct Flag {
        let process: ProcessReading
        let isStuck: Bool
        let isLeftover: Bool

        var id: String { (isStuck ? "processor.stuck." : "processor.leftover.") + process.name }
        var level: Level { isStuck && isLeftover ? .serious : .needsAttention }
    }

    private let reader: any ProcessSampling
    private let limits: ProcessorLimits

    /// Stable identity of the check.
    public let id = "processor"
    /// The part of the Mac it looks at.
    public let area = Area.processor
    /// What the shareable report calls the check.
    public let name: StaticString = "processor"

    /// A check that samples through `reader` and judges by `limits`.
    public init(reader: any ProcessSampling, limits: ProcessorLimits) {
        self.reader = reader
        self.limits = limits
    }

    /// Samples the process list. Refuses senseless limits and figures that cannot be true.
    public func collect() async throws -> ProcessSamples {
        guard limits.isValid else { throw ReadError.unavailable }
        let facts = try await reader.sample(count: limits.samples, spacing: .milliseconds(limits.spacingMilliseconds))
        guard facts.coreCount > 0, facts.samples.count >= Self.fewestSamples,
            facts.samples.first?.isEmpty == false,
            facts.samples.allSatisfy({ $0.allSatisfy(Self.isPossible) })
        else { throw ReadError.unavailable }
        return facts
    }

    /// At most five findings, the busiest process first.
    public func judge(_ facts: ProcessSamples) -> [Finding] {
        flags(in: facts).prefix(Self.mostFindings).map { finding(for: $0) }
    }

    /// Whole-Mac use, the busiest process and how many are stuck.
    public func readings(_ facts: ProcessSamples) -> [Metric] {
        [
            Metric(name: "wholeMacPercent", value: wholeMacPercent(facts), unit: .percent),
            Metric(name: "busiestPercent", value: busiestPercent(facts), unit: .percent),
            Metric(name: "stuckCount", value: Double(stuckCount(facts)), unit: .count),
        ]
    }

    /// The busiest process and the stuck count, as the report says them.
    public func reportLines(_ facts: ProcessSamples) -> [ReportLine] {
        let parts: [ReportLine.Part] = [
            .words("busiest process"), .percent(busiestPercent(facts)), .words("and"),
            .count(stuckCount(facts)), .words("stuck"),
        ]
        return [ReportLine(label: "Processor", parts: parts)]
    }

    /// The busiest processes of the last sample, for the Processor page.
    public func details(_ facts: ProcessSamples) -> ResourceDetails? {
        let flagged = Dictionary(
            flags(in: facts).prefix(Self.mostFindings).map { ($0.process.id, $0.id) },
            uniquingKeysWith: { first, _ in first })
        let busiest = (facts.samples.last ?? []).sorted { $0.processorPercent > $1.processorPercent }
        let rows = busiest.prefix(Self.mostRows).map { row(for: $0, at: facts.takenAt, findingID: flagged[$0.id]) }
        return ResourceDetails(rows: rows, takenAt: facts.takenAt)
    }

    /// The processes the findings call stuck, with their start times, for the background collector. It reads
    /// nothing and follows the same rule as `judge`.
    public func stuckProcesses(in facts: ProcessSamples) -> [StuckProcess] {
        flags(in: facts).prefix(Self.mostFindings).filter(\.isStuck).map {
            StuckProcess(name: $0.process.name, startedAt: $0.process.startedAt, ownerName: ownerName($0.process))
        }
    }

    private static func isPossible(_ process: ProcessReading) -> Bool {
        process.processorPercent.isFinite && process.processorPercent >= 0
            && process.cpuSeconds.isFinite && process.cpuSeconds >= 0
    }

    private func wholeMacPercent(_ facts: ProcessSamples) -> Double {
        let total = (facts.samples.last ?? []).reduce(0) { $0 + $1.processorPercent }
        return total / Double(max(facts.coreCount, 1))
    }

    private func busiestPercent(_ facts: ProcessSamples) -> Double {
        (facts.samples.last ?? []).map(\.processorPercent).max() ?? 0
    }

    /// Counted from the findings that are produced, so it never says more than the list holds.
    private func stuckCount(_ facts: ProcessSamples) -> Int {
        flags(in: facts).prefix(Self.mostFindings).count(where: \.isStuck)
    }

    /// Every process over a limit in all samples, busiest first, one per name.
    private func flags(in facts: ProcessSamples) -> [Flag] {
        guard let last = facts.samples.last else { return [] }
        let found = last.compactMap { process -> Flag? in
            guard !process.isSystem, let history = history(of: process.id, in: facts) else { return nil }
            let isStuck = history.allSatisfy { $0 >= limits.highPercent }
            let isLeftover = isClosedApp(process.owner) && history.allSatisfy { $0 >= limits.leftoverFloorPercent }
            guard isStuck || isLeftover else { return nil }
            return Flag(process: process, isStuck: isStuck, isLeftover: isLeftover)
        }
        var seen = Set<String>()
        return found.sorted { $0.process.processorPercent > $1.process.processorPercent }
            .filter { seen.insert($0.id).inserted }
    }

    /// The process's share in each sample, or nil if it is missing from any.
    private func history(of number: Int32, in facts: ProcessSamples) -> [Double]? {
        let shares = facts.samples.compactMap { sample in sample.first { $0.id == number }?.processorPercent }
        return shares.count == facts.samples.count ? shares : nil
    }

    private func isClosedApp(_ owner: OwnerApp) -> Bool {
        if case .app(_, false) = owner { true } else { false }
    }

    private func ownerName(_ process: ProcessReading) -> String? {
        if case .app(let name, _) = process.owner { name } else { nil }
    }

    private func finding(for flag: Flag) -> Finding {
        let process = flag.process
        let owner = ownerName(process).map { ", part of \($0)," } ?? ""
        let metrics = [Metric(name: "processorPercent", value: process.processorPercent, unit: .percent)]
        let title: String
        let explanation: String
        switch (flag.isStuck, flag.isLeftover) {
        case (true, true):
            title = "\(process.name)\(owner) is left over and busy"
            explanation =
                "\(process.name) belongs to an app that is no longer open, yet it keeps the processor busy. "
                + "That drains the battery and warms the Mac. You can quit it by hand in Activity Monitor."
        case (true, false):
            title = "\(process.name)\(owner) is stuck on the processor"
            explanation =
                "\(process.name) stayed above the limit in every sample. "
                + "That drains the battery and warms the Mac. You can quit it by hand in Activity Monitor."
        default:
            title = "\(process.name)\(owner) is left over"
            explanation =
                "\(process.name) belongs to an app that is no longer open, yet it is still using the processor. "
                + "That drains the battery. You can quit it by hand in Activity Monitor."
        }
        return Finding(
            id: flag.id, area: area, level: flag.level, title: title, explanation: explanation, metrics: metrics)
    }

    private func row(for process: ProcessReading, at takenAt: Date, findingID: String?) -> ResourceRow {
        let running = max(takenAt.timeIntervalSince(process.startedAt), 0)
        let average = running >= Self.secondsBeforeAverage ? process.cpuSeconds / running * 100 : nil
        var isOwnerRunning: Bool?
        if case .app(_, let isRunning) = process.owner { isOwnerRunning = isRunning }
        return ResourceRow(
            id: String(process.id), name: process.name, ownerName: ownerName(process),
            ownerIsRunning: isOwnerRunning, isSystem: process.isSystem, percent: process.processorPercent,
            averagePercentSinceStart: average, bytes: process.memoryBytes, runningSeconds: running,
            port: process.listeningPorts.first, findingID: findingID, startedAt: process.startedAt)
    }
}
