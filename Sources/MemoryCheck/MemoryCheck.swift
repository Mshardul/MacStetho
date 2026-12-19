import Foundation
import MacStethoCore
import MacStethoSettings

/// Warns about memory pressure, heavy swap use and servers that may have been forgotten.
///
/// Servers are grouped by exact process name, so case variants get separate findings.
public struct MemoryCheck: Check {
    private static let bytesPerGigabyte = 1_073_741_824.0
    private static let bytesPerMegabyte = 1_048_576.0
    private static let secondsPerDay = 86_400.0
    private static let mostServers = 3
    private static let mostRows = 15

    private let reader: any MemoryReading
    private let limits: MemoryLimits
    private let now: @Sendable () -> Date

    /// Stable identity of the check.
    public let id = "memory"
    /// The part of the Mac it looks at.
    public let area = Area.memory
    /// What the shareable report calls the check.
    public let name: StaticString = "memory"

    /// A check that reads through `reader` and judges by `limits`, using `now` as the time.
    public init(reader: any MemoryReading, limits: MemoryLimits, now: @escaping @Sendable () -> Date = Date.init) {
        self.reader = reader
        self.limits = limits
        self.now = now
    }

    /// Reads memory. Refuses senseless limits and figures that cannot be true.
    public func collect() async throws -> MemoryFacts {
        guard limits.isValid else { throw ReadError.unavailable }
        let facts = try await reader.memory()
        guard facts.totalBytes > 0, (0...facts.totalBytes).contains(facts.usedBytes),
            facts.swapUsedBytes >= 0, facts.swapTotalBytes >= facts.swapUsedBytes
        else { throw ReadError.unavailable }
        return facts
    }

    /// Pressure, swap and at most three servers, the biggest first.
    public func judge(_ facts: MemoryFacts) -> [Finding] {
        var found = [pressureFinding(facts), swapFinding(facts)].compactMap { $0 }
        found += servers(in: facts).map { serverFinding(for: $0) }
        return found
    }

    /// Memory in use, installed memory, swap in use and the pressure level.
    public func readings(_ facts: MemoryFacts) -> [Metric] {
        [
            Metric(name: "usedBytes", value: Double(facts.usedBytes), unit: .bytes),
            Metric(name: "totalBytes", value: Double(facts.totalBytes), unit: .bytes),
            Metric(name: "swapUsedBytes", value: Double(facts.swapUsedBytes), unit: .bytes),
            Metric(name: "pressureLevel", value: Double(pressureLevel(facts.pressure)), unit: .count),
        ]
    }

    /// Memory used of the total, swap and the pressure, with no names.
    public func reportLines(_ facts: MemoryFacts) -> [ReportLine] {
        let parts: [ReportLine.Part] = [
            .memoryGigabytes(Double(facts.usedBytes), .toNearestOrEven), .words("of"),
            .memoryGigabytes(Double(facts.totalBytes), .toNearestOrEven), .words("GB used, swap"),
            .memoryGigabytes(Double(facts.swapUsedBytes), .down), .words("GB, pressure"),
            .words(pressureWord(facts.pressure)),
        ]
        return [ReportLine(label: "Memory", parts: parts)]
    }

    /// The processes holding most memory, for the Memory page.
    public func details(_ facts: MemoryFacts) -> ResourceDetails? {
        let flagged = Dictionary(
            servers(in: facts).map { ($0.id, serverID(for: $0)) }, uniquingKeysWith: { first, _ in first })
        let rows = Self.biggestFirst(facts.busiest).prefix(Self.mostRows).map {
            row(for: $0, at: facts.takenAt, findingID: flagged[$0.id])
        }
        return ResourceDetails(rows: rows, takenAt: facts.takenAt)
    }

    /// Biggest memory first. Equal sizes go by name, then number, so the order never changes between runs.
    private static func biggestFirst(_ processes: [ProcessReading]) -> [ProcessReading] {
        processes.sorted {
            ($1.memoryBytes, $0.name, $0.id) < ($0.memoryBytes, $1.name, $1.id)
        }
    }

    /// Whether the name is a runtime, or a runtime followed only by a version such as "python3.12" or "node20".
    private static func isRuntime(_ name: String, in runtimes: Set<String>) -> Bool {
        let lowered = name.lowercased()
        return runtimes.contains { runtime in
            guard lowered.hasPrefix(runtime) else { return false }
            return lowered.dropFirst(runtime.count).allSatisfy { $0.isASCII && ($0.isNumber || $0 == ".") }
        }
    }

    private static func gigabytes(_ bytes: Int64) -> String {
        String(format: "%.1f", Double(bytes) / bytesPerGigabyte)
    }

    private func pressureLevel(_ pressure: MemoryPressure) -> Int {
        switch pressure {
        case .normal: 0
        case .warning: 1
        case .critical: 2
        }
    }

    private func pressureWord(_ pressure: MemoryPressure) -> StaticString {
        switch pressure {
        case .normal: "normal"
        case .warning: "warning"
        case .critical: "critical"
        }
    }

    private func pressureFinding(_ facts: MemoryFacts) -> Finding? {
        let metrics = [Metric(name: "pressureLevel", value: Double(pressureLevel(facts.pressure)), unit: .count)]
        switch facts.pressure {
        case .normal:
            return nil
        case .warning:
            return Finding(
                id: "memory.pressure", area: area, level: .needsAttention, title: "Memory is under pressure",
                explanation: "The system says memory is getting tight. Apps can slow down while it makes room.",
                metrics: metrics)
        case .critical:
            return Finding(
                id: "memory.pressure", area: area, level: .serious, title: "Memory is under heavy pressure",
                explanation: "The system says memory is very tight. Apps can slow down a lot or stall.",
                metrics: metrics)
        }
    }

    private func swapFinding(_ facts: MemoryFacts) -> Finding? {
        let used = Double(facts.swapUsedBytes)
        let isSerious = used >= limits.swapSeriousGigabytes * Self.bytesPerGigabyte
        guard isSerious || used >= limits.swapNeedsAttentionGigabytes * Self.bytesPerGigabyte else { return nil }
        let amount = Self.gigabytes(facts.swapUsedBytes)
        return Finding(
            id: "memory.swap", area: area, level: isSerious ? .serious : .needsAttention,
            title: "The disk is being used as extra memory",
            explanation: "I see \(amount) GB of swap in use. When memory runs short, the Mac uses the disk "
                + "as extra memory. That is slower, so apps can feel sluggish.",
            metrics: [Metric(name: "swapUsedBytes", value: used, unit: .bytes)])
    }

    /// Up to three servers that run a long time and hold memory, one per name, the biggest first.
    private func servers(in facts: MemoryFacts) -> [ProcessReading] {
        let runtimes = Set(limits.runtimes.map { $0.lowercased() })
        let minimumSeconds = limits.serverDays * Self.secondsPerDay
        let minimumBytes = limits.serverMemoryMegabytes * Self.bytesPerMegabyte
        let current = now()
        let found = Self.biggestFirst(facts.busiest).filter {
            !$0.isSystem && !$0.listeningPorts.isEmpty && Self.isRuntime($0.name, in: runtimes)
                && current.timeIntervalSince($0.startedAt) >= minimumSeconds
                && Double($0.memoryBytes) >= minimumBytes
        }
        var seen = Set<String>()
        return found.filter { seen.insert($0.name).inserted }.prefix(Self.mostServers).map { $0 }
    }

    private func serverID(for process: ProcessReading) -> String {
        "memory.devServer." + process.name
    }

    private func serverFinding(for process: ProcessReading) -> Finding {
        let days = Int(max(now().timeIntervalSince(process.startedAt), 0) / Self.secondsPerDay)
        let running = days < 1 ? "less than a day" : days == 1 ? "1 day" : "\(days) days"
        let port = process.listeningPorts.first.map(String.init) ?? ""
        let state = "running for \(running), holding \(Self.gigabytes(process.memoryBytes)) GB, port \(port)"
        return Finding(
            id: serverID(for: process), area: area, level: .needsAttention,
            title: "\(process.name) has a server running for a long time",
            explanation: "I found \(process.name) \(state). Nothing here shows whether anything uses it.",
            metrics: [Metric(name: "memoryBytes", value: Double(process.memoryBytes), unit: .bytes)])
    }

    private func row(for process: ProcessReading, at takenAt: Date, findingID: String?) -> ResourceRow {
        var isOwnerRunning: Bool?
        var ownerName: String?
        if case .app(let name, let isRunning) = process.owner {
            ownerName = name
            isOwnerRunning = isRunning
        }
        return ResourceRow(
            id: String(process.id), name: process.name, ownerName: ownerName, ownerIsRunning: isOwnerRunning,
            isSystem: process.isSystem, percent: nil, averagePercentSinceStart: nil, bytes: process.memoryBytes,
            runningSeconds: max(takenAt.timeIntervalSince(process.startedAt), 0),
            port: findingID == nil ? nil : process.listeningPorts.first, findingID: findingID,
            startedAt: process.startedAt)
    }
}
