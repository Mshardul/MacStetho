import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import Testing

let madeUpTime = Date(timeIntervalSince1970: 1_797_244_200)
private let gigabyte: Int64 = 1_073_741_824

/// A made-up process row. `started` is days before `madeUpTime`; nil means the start time is not known.
func row(
    _ name: String, gigabytes: Double? = nil, percent: Double? = nil, started: Double? = 1, owner: String? = nil,
    finding: String? = nil
) -> ResourceRow {
    ResourceRow(
        id: name, name: name, ownerName: owner, ownerIsRunning: nil, isSystem: false, percent: percent,
        averagePercentSinceStart: nil, bytes: gigabytes.map { Int64($0 * Double(gigabyte)) }, runningSeconds: 0,
        port: nil, findingID: finding, startedAt: started.map { madeUpTime.addingTimeInterval(-$0 * 86_400) })
}

private func checked(_ id: String, _ area: Area, rows: [ResourceRow], findings: [Finding] = []) -> CheckResult {
    CheckResult(
        checkID: id, area: area, outcome: .checked(findings),
        readings: [Metric(name: "usedBytes", value: 1_000, unit: .bytes)],
        details: ResourceDetails(rows: rows, takenAt: madeUpTime))
}

@Test func aCheckupBecomesOnePointWithoutNamesOfFindings() throws {
    let finding = Finding(
        id: "memory.pressure", area: .memory, level: .serious, title: "Made up title",
        explanation: "Made up explanation.")
    let many = (1...12).map { row("process\($0)", gigabytes: Double($0), percent: Double($0)) }
    let results = CheckupResults(results: [
        checked("processor", .processor, rows: many + [row("no start", gigabytes: 99, started: nil)]),
        checked("memory", .memory, rows: [row("process1", gigabytes: 1)], findings: [finding]),
    ])
    let point = try #require(HistoryRecorder.point(from: results, takenAt: madeUpTime, processesPerPoint: 8))
    #expect(point.processes.count == 8)
    #expect(point.processes.first?.name == "process12")
    #expect(!point.processes.contains { $0.name == "no start" })
    #expect(point.processes.filter { $0.name == "process1" }.isEmpty)
    let saved = try #require(String(bytes: JSONEncoder().encode(point), encoding: .utf8))
    #expect(!saved.contains("Made up"))
    #expect(point.readings.map(\.checkID) == ["processor", "memory"])
}

@Test func aCheckThatCouldNotRunLeavesAGapNotAZero() throws {
    let results = CheckupResults(results: [
        checked("processor", .processor, rows: []),
        CheckResult(checkID: "memory", area: .memory, outcome: .couldNotCheck(.permissionDenied)),
    ])
    let point = try #require(HistoryRecorder.point(from: results, takenAt: madeUpTime, processesPerPoint: 8))
    #expect(point.readings.map(\.checkID) == ["processor"])
    #expect(point.value(check: "memory", name: "usedBytes") == nil)
}

@Test func aCheckupWithNothingReadStoresNothing() async {
    let results = CheckupResults(results: [
        CheckResult(checkID: "memory", area: .memory, outcome: .couldNotCheck(.unavailable))
    ])
    let store = InMemoryHistoryStore()
    let summary = await HistoryRecorder(store: store).record(results, takenAt: madeUpTime, limits: .default)
    #expect(summary == nil)
    #expect(await store.summary().pointCount == 0)
}

@Test func aProcessSeenByBothChecksIsOneEntryWithBothReadings() throws {
    let results = CheckupResults(results: [
        checked("processor", .processor, rows: [row("node", percent: 12, owner: "Dev tool")]),
        checked("memory", .memory, rows: [row("node", gigabytes: 1.1)]),
    ])
    let point = try #require(HistoryRecorder.point(from: results, takenAt: madeUpTime, processesPerPoint: 8))
    #expect(point.processes.count == 1)
    #expect(point.processes.first?.percent == 12)
    #expect(point.processes.first?.bytes == Int64(1.1 * Double(gigabyte)))
    #expect(point.processes.first?.ownerName == "Dev tool")
}

@Test func aBatchOfPointsIsOneWriteAndKeepsTheSameRules() async throws {
    let limits = HistoryLimits.default
    func point(minutesAgo: Double) -> HistoryPoint {
        HistoryPoint(takenAt: madeUpTime.addingTimeInterval(-minutesAgo * 60), readings: [], processes: [])
    }
    let points = (0..<4).map { point(minutesAgo: Double($0) * 15) }
    let batched = InMemoryHistoryStore(now: { madeUpTime })
    _ = try await batched.append(points, limits: limits)
    let singles = InMemoryHistoryStore(now: { madeUpTime })
    for each in points { _ = try await singles.append(each, limits: limits) }
    #expect(try await batched.points(since: .distantPast) == singles.points(since: .distantPast))
    #expect(await batched.writeCount == 1)
    #expect(await singles.writeCount == 4)
    // Old points still age out in a batch, and an empty batch changes nothing.
    let old = point(minutesAgo: 100 * 24 * 60)
    let summary = try await batched.append([old, point(minutesAgo: 0)], limits: limits)
    #expect(summary.pointCount == 5)
    #expect(try await batched.append([], limits: limits).pointCount == 5)
}

@Test func retentionDropsByAgeThenBySize() {
    let limits = HistoryLimits(
        keepDays: 10, sizeCapMegabytes: 1, processesPerPoint: 8, minimumPoints: 3, minimumTrendDays: 2,
        lookBackDays: 7)
    func point(daysAgo: Double) -> HistoryPoint {
        HistoryPoint(takenAt: madeUpTime.addingTimeInterval(-daysAgo * 86_400), readings: [], processes: [])
    }
    // Each point "weighs" 400,000 bytes, so two fit under 1 MB.
    let weigh: ([HistoryPoint]) -> Int = { $0.count * 400_000 }
    let rules = HistoryRetention(now: madeUpTime, limits: limits, size: weigh)
    let aged = rules.adding(point(daysAgo: 0), to: [point(daysAgo: 12)])
    #expect(aged.kept.count == 1 && !aged.savingStopped)
    let full = rules.adding(point(daysAgo: 0), to: [point(daysAgo: 3), point(daysAgo: 2)])
    #expect(full.kept.map(\.takenAt) == [point(daysAgo: 2).takenAt, point(daysAgo: 0).takenAt])
    let tooBig = HistoryRetention(now: madeUpTime, limits: limits, size: { _ in 2_000_000 })
        .adding(point(daysAgo: 0), to: [point(daysAgo: 2)])
    #expect(tooBig.savingStopped)
    #expect(tooBig.kept.count == 1)
}
