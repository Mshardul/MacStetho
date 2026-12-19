import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoScreens
import MacStethoSettings
import Testing

private let epoch = Date(timeIntervalSince1970: 0)
private let gibibyte = 1_073_741_824.0

private func memoryPoint(daysAgo: Double, usedGB: Double, process: String? = nil) -> HistoryPoint {
    HistoryPoint(
        takenAt: epoch.addingTimeInterval(-daysAgo * 86_400 - 60),
        readings: [
            HistoryReading(checkID: "memory", name: "usedBytes", value: usedGB * gibibyte, unit: .bytes),
            HistoryReading(checkID: "memory", name: "totalBytes", value: 8 * gibibyte, unit: .bytes),
        ],
        processes: process.map {
            [HistoryProcess(name: $0, startedAt: epoch, ownerName: nil, percent: nil, bytes: 1_000_000_000, port: nil)]
        } ?? [])
}

private func store(_ points: [HistoryPoint]) -> InMemoryHistoryStore {
    InMemoryHistoryStore(points: points, now: { epoch })
}

private func memoryCheck() -> FakeResource {
    FakeResource(
        id: "memory", area: .memory, numbers: [Metric(name: "usedBytes", value: 5 * gibibyte, unit: .bytes)])
}

@MainActor @Test(.timeLimit(.minutes(1))) func historyStatesAreSaidDifferently() async {
    let three = [
        memoryPoint(daysAgo: 2, usedGB: 5), memoryPoint(daysAgo: 1, usedGB: 5.5), memoryPoint(daysAgo: 0, usedGB: 6),
    ]
    let model = makeModel(history: store(three))
    await model.open()
    var seen: [HistoryContent] = [model.content().history]
    #expect(seen[0].state == .saved && seen[0].rows.count == 3 && seen[0].offersClear)
    #expect(seen[0].doctorText.contains("Encrypted, readable only by you, left out of backups when macOS allows."))

    model.send(.setKeepHistory(false))
    await model.waitForChoices()
    seen.append(model.content().history)
    #expect(seen[1].state == .off)

    model.send(.askToClearHistory)
    seen.append(model.content().history)
    #expect(seen[2].state == .askingToClear)
    #expect(seen[2].confirmation?.text.contains("including any set-aside history files") == true)

    model.send(.clearHistory)
    await model.waitForHistory()
    seen.append(model.content().history)
    #expect(seen[3].state == .cleared)
    #expect(seen[3].rows.isEmpty)

    let fresh = makeModel()
    await fresh.open()
    seen.append(fresh.content().history)
    #expect(seen[4].state == .nothingSaved)
    #expect(seen[4].offersCheckup)

    let troubled = await troubledStates()
    #expect(troubled.map(\.state) == [.notAvailableNow, .olderSetAside, .pausedUntilCleared, .savingStopped])
    sayEachDifferently(seen + troubled)
}

/// The tab for each way the history can fail to be used as usual.
@MainActor private func troubledStates() async -> [HistoryContent] {
    var found: [HistoryContent] = []
    for state: HistoryState in [.notAvailableNow, .olderSetAside, .pausedUntilCleared, .savingStopped] {
        let model = makeModel(history: FixedHistory(state: state))
        await model.open()
        found.append(model.content().history)
    }
    return found
}

/// Every state has its own state and words (asking keeps the usual words and puts its question in a dialog), and
/// none claims what is not so.
private func sayEachDifferently(_ seen: [HistoryContent]) {
    #expect(Set(seen.map(\.state)).count == seen.count)
    #expect(Set(seen.filter { $0.state != .askingToClear }.map(\.doctorTitle)).count == seen.count - 1)
    for content in seen {
        let words = [content.doctorTitle, content.doctorText, content.subtitle].joined(separator: " ").lowercased()
        for banned in ["idle", "growing", "cannot read it"] { #expect(!words.contains(banned)) }
    }
}

/// A history that only says how it stands.
private struct FixedHistory: HistoryStoring {
    let state: HistoryState

    func append(_ point: HistoryPoint, limits: HistoryLimits) async throws -> HistorySummary { await summary() }
    func points(since: Date) async throws -> [HistoryPoint] { [] }
    func summary() async -> HistorySummary { HistorySummary(state: state, pointCount: 0, oldest: nil, bytes: 0) }
    func clear() async throws {}
}

@MainActor @Test(.timeLimit(.minutes(1))) func graphAppearsOnlyWithEnoughPoints() async {
    for (count, expectsLine) in [(2, false), (3, true)] {
        let points = (0..<count).map { memoryPoint(daysAgo: Double(count - $0), usedGB: 5) }
        let model = makeModel(extra: [memoryCheck()], history: store(points))
        await model.open()
        model.send(.setKeepHistory(false))
        await model.waitForChoices()
        model.send(.start)
        await model.waitForCheck()
        let graph = model.content().memory.graph
        #expect(graph.yLabels.count == 5)
        #expect(graph.dots.isEmpty == !expectsLine)
        #expect(
            graph.emptyMessage == (expectsLine ? nil : "I need at least 3 checkups to draw this. I have \(count)."))
        #expect(model.content().history.graph.yLabels.count == 5)
    }
}

@MainActor @Test(.timeLimit(.minutes(1))) func historyRowsHoldNoNames() async {
    let points = (0..<4).map { memoryPoint(daysAgo: Double($0), usedGB: 5, process: "SecretApp") }
    let model = makeModel(extra: [memoryCheck()], history: store(points))
    await model.open()
    let content = model.content().history
    let words =
        (content.rows.flatMap { [$0.time, $0.summary] } + content.graph.yLabels + content.graph.timeLabels(count: 4))
        + [content.graph.title, content.doctorText, content.subtitle]
    #expect(!words.joined(separator: " ").contains("SecretApp"))
    #expect(content.rows.first?.summary == "memory 5.0 of 8 GB")
}
