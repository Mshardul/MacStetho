import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import Testing

private let gibibyte = 1_073_741_824.0
private let reader = TrendReader(limits: .default)

/// A made-up checkup `daysAgo` before `madeUpTime`.
private func checkup(
    _ daysAgo: Double, swapGiB: Double? = nil, processes: [HistoryProcess] = [], processorPercent: Double? = nil
) -> HistoryPoint {
    var readings: [HistoryReading] = []
    if let swapGiB {
        readings.append(
            HistoryReading(checkID: "memory", name: "swapUsedBytes", value: swapGiB * gibibyte, unit: .bytes))
    }
    if let processorPercent {
        readings.append(
            HistoryReading(checkID: "processor", name: "wholeMacPercent", value: processorPercent, unit: .percent))
    }
    return HistoryPoint(
        takenAt: madeUpTime.addingTimeInterval(-daysAgo * 86_400), readings: readings, processes: processes)
}

private func node(_ gibibytes: Double?, started: Double = 4) -> HistoryProcess {
    HistoryProcess(
        name: "node", startedAt: madeUpTime.addingTimeInterval(-started * 86_400), ownerName: "Dev tool", percent: nil,
        bytes: gibibytes.map { Int64($0 * gibibyte) }, port: 3000)
}

private func growing(_ values: [Double?], daysApart: Double = 0.75) -> [HistoryPoint] {
    values.enumerated().map { index, value in
        checkup(Double(values.count - 1 - index) * daysApart, processes: [node(value)])
    }
}

/// Checkups with these swap sizes, the last one now, each `daysApart` after the one before.
private func swapLine(_ sizes: [Double], daysApart: Double = 0.75) -> [HistoryPoint] {
    sizes.enumerated().map { checkup(Double(sizes.count - 1 - $0.offset) * daysApart, swapGiB: $0.element) }
}

@Test func swapDoublingOverDaysIsAFinding() throws {
    let points = swapLine([1.4, 1.6, 2.0, 2.6, 3.1])
    let found = try #require(reader.findings(in: points, now: madeUpTime).first)
    #expect(found.id == "memory.swapTrend")
    #expect(found.level == .needsAttention)
    #expect(found.actions.isEmpty)
    #expect(found.explanation.contains("1.4 to 3.1 GB over 3 days"))
}

@Test func belowTheMinimumsThereIsNoFindingAndNoGraph() {
    #expect(reader.findings(in: swapLine([1.4, 2.0, 2.6, 3.1], daysApart: 1), now: madeUpTime).isEmpty)
    // Five points, but all within one day.
    #expect(reader.findings(in: swapLine([1.4, 1.6, 2.0, 2.6, 3.1], daysApart: 0.1), now: madeUpTime).isEmpty)
    // Doubling, but under 1 GB to start with.
    #expect(reader.findings(in: swapLine([0.4, 0.5, 0.6, 0.7, 0.9]), now: madeUpTime).isEmpty)
    let line = reader.series(.processorUse, in: [checkup(2, processorPercent: 20), checkup(1, processorPercent: 25)])
    #expect(line.count == 2 && !reader.hasEnoughForGraph(line))
    let three = reader.series(.processorUse, in: (0...2).map { checkup(Double($0), processorPercent: 20) })
    #expect(reader.hasEnoughForGraph(three))
}

@Test func aRestartIsNotATrend() {
    // Swap was 2.5 GB, the Mac restarted, and swap climbs again from near nothing.
    #expect(reader.findings(in: swapLine([2.5, 0.1, 0.3, 0.6, 0.9]), now: madeUpTime).isEmpty)
    // A process's memory drops to a third on the restart, then climbs.
    let memory = growing([1.2, 0.3, 0.5, 0.8, 1.0])
    #expect(reader.findings(in: memory, now: madeUpTime).isEmpty)
}

@Test func sameNameWithAnotherStartTimeIsAnotherProcess() {
    let oldOne = (0..<3).map { checkup(Double(5 - $0) * 0.75, processes: [node(0.4, started: 9)]) }
    let newOne = (0..<3).map { checkup(Double(2 - $0) * 0.75, processes: [node(1.1, started: 1)]) }
    #expect(reader.findings(in: oldOne + newOne, now: madeUpTime).isEmpty)
}

@Test func growthIsDescribedWithoutIdleOrGrowing() throws {
    let found = try #require(reader.findings(in: growing([0.4, 0.55, 0.7, 0.9, 1.1]), now: madeUpTime).first)
    #expect(found.id == "memory.growth.node")
    #expect(found.actions.isEmpty)
    let words = (found.title + " " + found.explanation).lowercased()
    #expect(!words.contains("idle") && !words.contains("growing"))
    #expect(words.contains("3 days") && words.contains("dev tool"))
    #expect(words.contains("from 410 mb to 1.1 gb"))
}

@Test func aDipOrAGapDoesNotBreakOrFakeGrowth() {
    // A 10% dip means it is not a steady rise.
    #expect(reader.findings(in: growing([0.4, 0.7, 0.6, 0.9, 1.1]), now: madeUpTime).isEmpty)
    // Absent from two checkups, but present in five over three days: still steady growth.
    var points = growing([0.4, 0.55, nil, nil, 0.7, 0.9, 1.1])
    points = points.enumerated().map { index, point in
        [2, 3].contains(index) ? checkup(Double(6 - index) * 0.75) : point
    }
    #expect(reader.findings(in: points, now: madeUpTime).count == 1)
    // A missing number ends the series: only three points follow it.
    #expect(reader.findings(in: growing([0.4, 0.55, 0.7, nil, 0.9, 1.0, 1.1]), now: madeUpTime).isEmpty)
}

@Test func networkTrafficRateIsReceivePlusSendAndAMissingRateIsAGap() {
    func point(_ minutesAgo: Double, receive: Double?, send: Double?) -> HistoryPoint {
        var readings: [HistoryReading] = []
        if let receive {
            readings.append(HistoryReading(checkID: "network", name: "receiveRate", value: receive, unit: .bytes))
        }
        if let send {
            readings.append(HistoryReading(checkID: "network", name: "sendRate", value: send, unit: .bytes))
        }
        return HistoryPoint(
            takenAt: madeUpTime.addingTimeInterval(-minutesAgo * 60), readings: readings, processes: [])
    }
    let line = reader.series(
        .networkTrafficRate,
        in: [
            point(30, receive: 1_000_000, send: 200_000), point(15, receive: 2_000_000, send: nil),
            point(0, receive: 2_400_000, send: 800_000),
        ])
    #expect(line.map(\.value) == [1_200_000, 3_200_000])
    #expect(line.count == 2 && !reader.hasEnoughForGraph(line))
}

@Test func nothingPersonalInTrendText() throws {
    let swap = swapLine([1.4, 1.6, 2.0, 2.6, 3.1])
    let found = reader.findings(in: swap + growing([0.4, 0.55, 0.7, 0.9, 1.1]), now: madeUpTime)
    #expect(found.count == 2)
    #expect(found.allSatisfy { !($0.title + $0.explanation).contains("/") })
}
