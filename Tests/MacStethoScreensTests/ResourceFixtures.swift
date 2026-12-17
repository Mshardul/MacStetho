import Foundation
import MacStethoCore

/// A processor or memory check that gives made-up results.
struct FakeResource: Check {
    var id: String
    var area: Area
    var findings: [Finding] = []
    var numbers: [Metric] = []
    var list: ResourceDetails?
    var failure: (any Error)?
    var lines: [ReportLine] = []
    let name: StaticString = "fake"

    func collect() async throws -> Int {
        if let failure { throw failure }
        return 0
    }

    func judge(_ facts: Int) -> [Finding] { findings }

    func readings(_ facts: Int) -> [Metric] { numbers }

    func reportLines(_ facts: Int) -> [ReportLine] { lines }

    func details(_ facts: Int) -> ResourceDetails? { list }
}

let fixtureTime = Date(timeIntervalSince1970: 1_797_244_200)
private let gigabyte: Int64 = 1_073_741_824

func resourceRow(
    _ id: String, _ name: String, owner: String? = nil, isOpen: Bool? = nil, isSystem: Bool = false,
    percent: Double? = nil, gigabytes: Double? = nil, days: Double = 0, port: Int? = nil, finding: String? = nil
) -> ResourceRow {
    ResourceRow(
        id: id, name: name, ownerName: owner, ownerIsRunning: owner == nil ? nil : (isOpen ?? true),
        isSystem: isSystem, percent: percent, averagePercentSinceStart: percent.map { $0 * 0.7 },
        bytes: gigabytes.map { Int64($0 * Double(gigabyte)) }, runningSeconds: days * 86_400 + 3600, port: port,
        findingID: finding)
}

private func processorFinding(_ id: String, level: Level = .needsAttention) -> Finding {
    Finding(id: id, area: .processor, level: level, title: "Made up", explanation: "Made up.")
}

private let wholeMac = Metric(name: "wholeMacPercent", value: 23, unit: .percent)

/// A processor check with a busy app, a quiet one and part of macOS.
func processorCheck(stuck: Bool = false, leftover: Bool = false) -> FakeResource {
    var rows = [
        resourceRow("11", "Dropbox", percent: 4),
        resourceRow("12", "Code Helper (Renderer)", owner: "Visual Studio Code", percent: 6),
        resourceRow("13", "WindowServer", isSystem: true, percent: 3),
    ]
    var findings: [Finding] = []
    if stuck {
        let id = "processor.stuck.Google Chrome Helper (Renderer)"
        findings.append(processorFinding(id))
        rows.append(
            resourceRow("10", "Google Chrome Helper (Renderer)", owner: "Google Chrome", percent: 97, finding: id))
    }
    if leftover {
        let id = "processor.leftover.Adobe Creative Cloud Helper"
        findings.append(processorFinding(id))
        rows.append(
            resourceRow(
                "14", "Adobe Creative Cloud Helper", owner: "Adobe Creative Cloud", isOpen: false, percent: 40,
                finding: id))
    }
    return FakeResource(
        id: "processor", area: .processor, findings: findings, numbers: [wholeMac],
        list: ResourceDetails(rows: rows, takenAt: fixtureTime))
}

private let memoryReadings = [
    Metric(name: "usedBytes", value: 6.3 * Double(gigabyte), unit: .bytes),
    Metric(name: "totalBytes", value: 8 * Double(gigabyte), unit: .bytes),
    Metric(name: "swapUsedBytes", value: 3.1 * Double(gigabyte), unit: .bytes),
]

/// A memory check with a big browser part, a part of macOS and optionally a long-running server and swap.
func memoryCheck(server: Bool = false, swap: Bool = false) -> FakeResource {
    var rows = [
        resourceRow("21", "Google Chrome Helper (Renderer)", owner: "Google Chrome", gigabytes: 1.8),
        resourceRow("22", "kernel_task", isSystem: true, gigabytes: 1.2),
    ]
    var findings: [Finding] = []
    if swap {
        findings.append(
            Finding(
                id: "memory.swap", area: .memory, level: .serious, title: "The disk is being used as extra memory",
                explanation: "I see 3.1 GB of swap in use."))
    }
    if server {
        let id = "memory.devServer.node"
        findings.append(
            Finding(
                id: id, area: .memory, level: .needsAttention, title: "node has a server running for a long time",
                explanation:
                    "I found node running for 3 days, holding 1.1 GB, port 3000. "
                    + "Nothing here shows whether anything uses it."))
        rows.append(resourceRow("23", "node", gigabytes: 1.1, days: 3, port: 3000, finding: id))
    }
    return FakeResource(
        id: "memory", area: .memory, findings: findings, numbers: memoryReadings,
        list: ResourceDetails(rows: rows, takenAt: fixtureTime))
}
