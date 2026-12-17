import Foundation
import MacStethoCore
import MacStethoSettings
import MemoryCheck
import Testing

private struct FakeReader: MemoryReading {
    let facts: MemoryFacts

    func memory() async throws -> MemoryFacts { facts }
}

private struct RefusedReader: MemoryReading {
    func memory() async throws -> MemoryFacts { throw ReadError.permissionDenied }
}

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let gibibyte: Int64 = 1_073_741_824
private let day: TimeInterval = 86_400

private func process(
    _ name: String, number: Int32 = 1, isSystem: Bool = false, days: Double = 3, bytes: Int64 = gibibyte,
    ports: [Int] = [3000]
) -> ProcessReading {
    ProcessReading(
        id: number, startedAt: now.addingTimeInterval(-days * day), name: name, owner: .none, isSystem: isSystem,
        processorPercent: 1, cpuSeconds: 100, memoryBytes: bytes, listeningPorts: ports)
}

private func facts(
    used: Int64 = 4 * gibibyte, swap: Int64 = 0, swapTotal: Int64 = 8 * gibibyte,
    pressure: MemoryPressure = .normal, busiest: [ProcessReading] = []
) -> MemoryFacts {
    MemoryFacts(
        totalBytes: 8 * gibibyte, usedBytes: used, swapUsedBytes: swap, swapTotalBytes: swapTotal,
        pressure: pressure, busiest: busiest, takenAt: now)
}

private func run(_ facts: MemoryFacts) async -> CheckResult {
    await MemoryCheck(reader: FakeReader(facts: facts), limits: .default, now: { now }).run()
}

private func findings(_ result: CheckResult) -> [Finding] {
    guard case .checked(let found) = result.outcome else { return [] }
    return found
}

struct Case: Sendable, CustomTestStringConvertible {
    let label: String
    let facts: MemoryFacts
    let id: String?
    let level: Level?

    var testDescription: String { label }
}

private let cases = [
    Case(label: "normal, no swap", facts: facts(), id: nil, level: nil),
    Case(label: "warning", facts: facts(pressure: .warning), id: "memory.pressure", level: .needsAttention),
    Case(label: "critical", facts: facts(pressure: .critical), id: "memory.pressure", level: .serious),
    Case(label: "swap 1.99 GiB", facts: facts(swap: gibibyte * 199 / 100), id: nil, level: nil),
    Case(label: "swap 2 GiB", facts: facts(swap: 2 * gibibyte), id: "memory.swap", level: .needsAttention),
    Case(label: "swap 3.99 GiB", facts: facts(swap: gibibyte * 399 / 100), id: "memory.swap", level: .needsAttention),
    Case(label: "swap 4 GiB", facts: facts(swap: 4 * gibibyte), id: "memory.swap", level: .serious),
]

@Test(arguments: cases)
func pressureAndSwapLevels(given: Case) async throws {
    let found = findings(await run(given.facts))
    guard let id = given.id, let level = given.level else {
        #expect(found.isEmpty)
        return
    }
    let finding = try #require(found.first)
    #expect(found.count == 1 && finding.actions.isEmpty)
    #expect(finding.id == id)
    #expect(finding.level == level)
}

@Test func forgottenServerIsDescribedWithoutIdleOrGrowing() async throws {
    let server = process("node", bytes: Int64(1.1 * Double(gibibyte)))
    let found = findings(await run(facts(busiest: [server])))
    let finding = try #require(found.first)
    #expect(found.count == 1 && finding.actions.isEmpty)
    #expect(finding.id == "memory.devServer.node")
    #expect(finding.level == .needsAttention)
    let words = "\(finding.title) \(finding.explanation)".lowercased()
    #expect(!words.contains("idle") && !words.contains("grow"))
    #expect(words.contains("3 days") && words.contains("3000") && words.contains("1.1 gb"))
    #expect(finding.explanation.contains("Nothing here shows whether anything uses it."))
}

@Test func ordinaryProcessesAreNotServers() async {
    let busiest = [
        process("node", number: 1, days: 0.5),
        process("python", number: 2, ports: []),
        process("Safari", number: 3),
        process("node", number: 4, isSystem: true),
        process("ruby", number: 5, bytes: 100_000_000),
    ]
    #expect(findings(await run(facts(busiest: busiest))).isEmpty)
}

@Test func versionedRuntimeNamesAreServers() async {
    let busiest = [
        process("python3", number: 1),
        process("Python3.12", number: 2),
        process("nodemon", number: 3),
        process("pythonista", number: 4),
    ]
    let ids = findings(await run(facts(busiest: busiest))).map(\.id)
    #expect(Set(ids) == ["memory.devServer.python3", "memory.devServer.Python3.12"])
}

@Test func impossibleFiguresCouldNotCheck() async {
    let aboveTotal = await run(facts(used: 9 * gibibyte))
    let negativeSwap = await run(facts(swap: -1))
    let swapAboveTotal = await run(facts(swap: 9 * gibibyte))
    for result in [aboveTotal, negativeSwap, swapAboveTotal] {
        #expect(result.outcome == .couldNotCheck(.unavailable))
    }
}

@Test func refusedReadIsCouldNotCheck() async {
    let result = await MemoryCheck(reader: RefusedReader(), limits: .default).run()
    #expect(result.outcome == .couldNotCheck(.permissionDenied))
}

@Test func reportCarriesNoNames() async throws {
    let busiest = [process("node"), process("Photo tool", number: 2, ports: [])]
    let result = await run(facts(swap: 3 * gibibyte, pressure: .warning, busiest: busiest))
    #expect(findings(result).contains { $0.id == "memory.devServer.node" })
    let line = try #require(result.report.first)
    #expect(result.report.count == 1)
    #expect("\(line.label)" == "Memory")
    let expected: [ReportLine.Part] = [
        .memoryGigabytes(Double(4 * gibibyte), .toNearestOrEven), .words("of"),
        .memoryGigabytes(Double(8 * gibibyte), .toNearestOrEven), .words("GB used, swap"),
        .memoryGigabytes(Double(3 * gibibyte), .down), .words("GB, pressure"), .words("warning"),
    ]
    #expect(line.parts == expected)
    #expect(result.details?.rows.first { $0.name == "node" }?.findingID == "memory.devServer.node")
}
