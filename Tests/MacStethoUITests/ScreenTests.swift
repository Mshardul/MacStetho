import Foundation
import MacStethoCore
import MacStethoScreens
import MacStethoUI
import Testing

private func screen(
    _ phase: Phase, page: Page = .scan, notices: [String] = [], list: Bool = false
) -> ScreenContent {
    ScreenContent(
        page: page, phase: phase, subtitle: "M1, 8 GB. Checked 2 minutes ago.",
        chip: "Apple M1", notices: notices, showsCheckList: list)
}

private func home(_ outcome: CheckOutcome, free: Double, disabled: Bool = false) -> Phase {
    let readings = [
        Metric(name: "freeBytes", value: free, unit: .bytes),
        Metric(name: "totalBytes", value: 256e9, unit: .bytes),
    ]
    let result = CheckResult(checkID: "diskSpace", area: .disk, outcome: outcome, readings: readings)
    let results = CheckupResults(results: disabled ? [] : [result])
    return .home(HomeContent(results: results, disabled: disabled ? ["diskSpace"] : []))
}

private func found(_ level: Level) -> CheckOutcome {
    let finding = Finding(
        id: "diskSpace.startupDisk", area: .disk, level: level, title: "Made up", explanation: "Made up.")
    return .checked([finding])
}

private func screens() -> [(String, ScreenContent)] {
    let fine = home(.checked([]), free: 98e9)
    return [
        ("welcome", screen(.welcome)), ("check-list", screen(.welcome, list: true)),
        ("checking", screen(.checking(progress: 0.6))),
        ("home-fine", screen(fine)),
        ("home-attention", screen(home(found(.needsAttention), free: 31e9))),
        ("home-serious", screen(home(found(.serious), free: 15e9))),
        ("home-no-permission", screen(home(.couldNotCheck(.permissionDenied), free: 0))),
        ("home-not-read", screen(home(.couldNotCheck(.failed), free: 0))),
        ("home-switched-off", screen(home(.checked([]), free: 0, disabled: true))),
        ("home-notice", screen(fine, notices: ["Your settings file could not be read."])),
        ("not-built", screen(.welcome, page: .network)),
    ]
}

private typealias Resource = ResourcePageContent

private func resource(
    _ name: String, _ state: Resource.State, rows: [Resource.Row] = [], detail: Resource.Detail? = nil,
    selected: String? = nil, graph: TrendGraph = madeUpGraph(dots: 6)
) -> Resource {
    Resource(
        state: state, title: "Made up", subtitle: "Made up.", rows: rows,
        advice: Resource.Advice(title: "Made up \(name)", text: "Made up text.\nMade up second paragraph."),
        detail: detail, selected: selected, graph: graph)
}

private let madeUpStart = Date(timeIntervalSince1970: 1_800_000_000)

/// A chart of made-up checkups twelve hours apart, or an empty one with a message over it.
private func madeUpGraph(dots count: Int) -> TrendGraph {
    let dots = (0..<count).map { index in
        TrendGraph.Dot(
            date: madeUpStart.addingTimeInterval(Double(index) * 43_200), fraction: 0.4 + 0.1 * Double(index % 4))
    }
    return TrendGraph(
        title: "Made up use, from saved checkups", yLabels: ["8 GB", "6 GB", "4 GB", "2 GB", "0"], dots: dots,
        emptyMessage: count == 0 ? "I need at least 3 checkups to draw this. I have 0." : nil,
        timeZone: TimeZone(identifier: "UTC") ?? .current)
}

private func madeUpHistory(_ state: HistoryContent.State, rows: Int = 3) -> HistoryContent {
    let list = (0..<rows).map {
        HistoryContent.Row(id: "r\($0)", time: "Made up time \($0)", summary: "Made up numbers \($0)")
    }
    let graph = madeUpGraph(dots: state == .saved || state == .off ? 6 : 0)
    return HistoryContent(
        state: state, subtitle: "Made up subtitle.", rows: list, graph: graph, doctorTitle: "Made up \(state)",
        doctorText: "Made up first paragraph.\nMade up second paragraph.",
        mood: state == .saved ? .content : .puzzled, offersClear: state != .nothingSaved,
        offersCheckup: state == .nothingSaved,
        confirmation: state == .askingToClear
            ? HistoryContent.Confirmation(
                title: "Made up question?", text: "Made up sentence about what is deleted.", confirm: "Do it",
                cancel: "Keep it")
            : nil)
}

private func resourceScreens() -> [(String, ScreenContent)] {
    let rows = [
        Resource.Row(id: "a", name: "Made Up Helper", note: "Made Up App", value: "99%", fraction: 0.99, tone: .bad),
        Resource.Row(id: "b", name: "Made Up Daemon", note: "", value: "30%", fraction: 0.3, tone: .warning),
        Resource.Row(
            id: "c", name: "Made Up Ignored", note: "Made Up App", value: "4%", fraction: 0.04, isIgnored: true),
    ]
    let detail = Resource.Detail(
        title: "Made Up Helper", tag: "Stuck", tagTone: .warning, why: "Made up why.", note: "Made up note.",
        facts: [Resource.Fact(label: "Belongs to", value: "Made Up App"), Resource.Fact(label: "Now", value: "99%")],
        isSystem: false)
    let states: [(String, Resource?)] = [
        ("not-checked", nil), ("checking", resource("checking", .checking)),
        ("switched-off", resource("switched off", .switchedOff)),
        ("not-read", resource("not read", .couldNotCheck(.failed))),
        ("no-permission", resource("no permission", .couldNotCheck(.permissionDenied))),
        ("calm", resource("calm", .ready(calm: true), rows: rows)),
        ("busy", resource("busy", .ready(calm: false), rows: rows)),
        ("picked", resource("picked", .ready(calm: false), rows: rows, detail: detail, selected: "a")),
        ("graph-empty", resource("graph empty", .ready(calm: true), rows: rows, graph: madeUpGraph(dots: 0))),
    ]
    return states.flatMap { name, content in
        [
            ("processor-\(name)", resourcePage(.processor, content)),
            ("memory-\(name)", resourcePage(.memory, content)),
        ]
    }
}

private func resourcePage(_ page: Page, _ content: Resource?) -> ScreenContent {
    let shown = content ?? .notChecked(page)
    let phase = shown.state == .checking ? Phase.checking(progress: 0.5) : .welcome
    return ScreenContent(
        page: page, phase: phase, subtitle: "Made up.", chip: "Apple M1", notices: [], showsCheckList: false,
        processor: page == .processor ? shown : .notChecked(.processor),
        memory: page == .memory ? shown : .notChecked(.memory))
}

private let item = TreatItem(
    id: "diskSpace.startupDisk", title: "Startup disk running low", summary: "15 GB free of 256",
    explanation: "Made up.", level: .needsAttention)

private func page(
    _ page: Page, treat: TreatContent = TreatContent(empty: .notChecked), ignored: IgnoredContent = IgnoredContent(),
    record: RecordTab = .report, report: String? = nil, tab: SettingsTab = .ignored,
    general: GeneralContent = GeneralContent(), history: HistoryContent = .nothingSaved
) -> ScreenContent {
    ScreenContent(
        page: page, phase: .welcome, subtitle: "Made up.", chip: "Apple M1", notices: [], showsCheckList: false,
        treat: treat, ignored: ignored, recordTab: record, settingsTab: tab, general: general, report: report,
        history: history)
}

private func historyScreens() -> [(String, ScreenContent)] {
    let states: [HistoryContent.State] = [
        .nothingSaved, .saved, .off, .notAvailableNow, .olderSetAside, .pausedUntilCleared, .savingStopped,
        .askingToClear, .cleared,
    ]
    return states.map { state in
        (
            "record-history-\(state)",
            page(.record, record: .history, history: madeUpHistory(state, rows: state == .saved ? 8 : 3))
        )
    }
}

private func treatScreens() -> [(String, ScreenContent)] {
    let empties = TreatContent.Empty.allCases.map { empty in
        ("treat-\(empty)", page(.treat, treat: TreatContent(empty: empty)))
    }
    return empties + [
        ("treat-list", page(.treat, treat: TreatContent(items: [item], mood: .worried))),
        ("treat-chosen", page(.treat, treat: TreatContent(items: [item], selected: item.id, mood: .worried))),
        (
            "treat-cannot-ignore",
            page(.treat, treat: TreatContent(items: [item], selected: item.id, canIgnore: false))
        ),
        ("treat-message", page(.treat, treat: TreatContent(items: [item], message: "Made up message."))),
    ]
}

private func pageScreens() -> [(String, ScreenContent)] {
    let row = IgnoredContent.Row(id: item.id, title: item.title, note: "ignored on 2026-12-14")
    return [
        ("record-report", page(.record, report: "MacStetho health report\n\nDisk         15 GB free of 256")),
        ("record-none", page(.record)),
        ("settings-ignored", page(.settings, ignored: IgnoredContent(rows: [row]))),
        ("settings-none", page(.settings)),
        ("settings-loading", page(.settings, ignored: IgnoredContent(state: .loading))),
        ("settings-unreadable", page(.settings, ignored: IgnoredContent(state: .unreadable))),
        ("settings-general", page(.settings, tab: .general)),
        ("settings-general-off", page(.settings, tab: .general, general: GeneralContent(moodFollowsMac: false))),
        ("settings-general-history-off", page(.settings, tab: .general, general: GeneralContent(keepHistory: false))),
        (
            "settings-general-message",
            page(.settings, tab: .general, general: GeneralContent(message: "Made up message."))
        ),
    ]
}

@MainActor @Test func everyScreenDraws() throws {
    let all = screens() + treatScreens() + pageScreens() + historyScreens() + resourceScreens()
    let images = try all.map { try render(WindowView(content: $0.1) { _ in }, name: $0.0) }
    #expect(Set(images).count == all.count)
}
