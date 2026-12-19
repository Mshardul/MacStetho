import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoScreens
import MacStethoSettings
import Testing

private let epoch = Date(timeIntervalSince1970: 0)
private let gibibyte = 1_073_741_824.0

private func emptyStore(_ points: [HistoryPoint] = []) -> InMemoryHistoryStore {
    InMemoryHistoryStore(points: points, now: { epoch })
}

/// Five checkups over three days that show swap doubling.
private func swapRising() -> [HistoryPoint] {
    [1.4, 1.6, 2.0, 2.6, 3.1].enumerated().map { index, swap in
        HistoryPoint(
            takenAt: epoch.addingTimeInterval(-Double(4 - index) * 0.75 * 86_400 - 60),
            readings: [HistoryReading(checkID: "memory", name: "swapUsedBytes", value: swap * gibibyte, unit: .bytes)],
            processes: [])
    }
}

private func memoryCheck() -> FakeResource {
    FakeResource(
        id: "memory", area: .memory, numbers: [Metric(name: "swapUsedBytes", value: 3.1 * gibibyte, unit: .bytes)])
}

@MainActor @Test(.timeLimit(.minutes(1))) func aCompletedCheckupIsRecordedAndAStoppedOneIsNot() async {
    let store = emptyStore()
    let model = makeModel(extra: [memoryCheck()], history: store)
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    #expect(await store.summary().pointCount == 1)

    let gate = Gate()
    let held = makeModel(gate: gate, history: store)
    await held.open()
    held.send(.start)
    await gate.entered()
    held.send(.stop)
    await gate.open()
    await held.waitForCheck()
    #expect(await store.summary().pointCount == 1)
}

@MainActor @Test(.timeLimit(.minutes(1))) func keepHistoryOffRecordsNothing() async {
    let store = emptyStore(swapRising())
    let model = makeModel(extra: [memoryCheck()], history: store)
    await model.open()
    model.send(.setKeepHistory(false))
    await model.waitForChoices()
    model.send(.start)
    await model.waitForCheck()
    #expect(await store.summary().pointCount == 5)

    model.send(.askToClearHistory)
    model.send(.clearHistory)
    await model.waitForHistory()
    #expect(await store.summary().pointCount == 0)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aTrendFindingReachesTheMemoryResultAndCanBeIgnored() async {
    let model = makeModel(extra: [memoryCheck()], history: emptyStore(swapRising()))
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    model.send(.ignore("memory.swapTrend"))
    await model.waitForList()
    #expect(model.content().ignored.rows.map(\.id) == ["memory.swapTrend"])
}

@MainActor @Test(.timeLimit(.minutes(1))) func aBrokenHistoryDoesNotStopTheCheckup() async {
    let model = makeModel(extra: [memoryCheck()], history: BrokenHistory())
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    #expect(model.content().report != nil)
}

private struct BrokenHistory: HistoryStoring {
    func append(_ point: HistoryPoint, limits: HistoryLimits) async throws -> HistorySummary {
        throw HistoryError.notAvailableNow
    }

    func points(since: Date) async throws -> [HistoryPoint] { throw HistoryError.notAvailableNow }

    func summary() async -> HistorySummary {
        HistorySummary(state: .notAvailableNow, pointCount: 0, oldest: nil, bytes: 0)
    }

    func clear() async throws { throw HistoryError.notAvailableNow }
}
