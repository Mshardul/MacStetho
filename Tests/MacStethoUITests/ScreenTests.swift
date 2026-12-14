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
    return .home(HomeContent(results: results, diskDisabled: disabled))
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
        ("not-built", screen(.welcome, page: .processor)),
    ]
}

private let item = TreatItem(
    id: "diskSpace.startupDisk", title: "Startup disk running low", summary: "15 GB free of 256",
    explanation: "Made up.", level: .needsAttention)

private func page(
    _ page: Page, treat: TreatContent = TreatContent(empty: .notChecked), ignored: IgnoredContent = IgnoredContent(),
    record: RecordTab = .report, report: String? = nil, tab: SettingsTab = .ignored,
    general: GeneralContent = GeneralContent()
) -> ScreenContent {
    ScreenContent(
        page: page, phase: .welcome, subtitle: "Made up.", chip: "Apple M1", notices: [], showsCheckList: false,
        treat: treat, ignored: ignored, recordTab: record, settingsTab: tab, general: general, report: report)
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
        ("record-history", page(.record, record: .history)),
        ("settings-ignored", page(.settings, ignored: IgnoredContent(rows: [row]))),
        ("settings-none", page(.settings)),
        ("settings-loading", page(.settings, ignored: IgnoredContent(state: .loading))),
        ("settings-unreadable", page(.settings, ignored: IgnoredContent(state: .unreadable))),
        ("settings-general", page(.settings, tab: .general)),
        ("settings-general-off", page(.settings, tab: .general, general: GeneralContent(moodFollowsMac: false))),
        (
            "settings-general-message",
            page(.settings, tab: .general, general: GeneralContent(message: "Made up message."))
        ),
    ]
}

@MainActor @Test func everyScreenDraws() throws {
    let all = screens() + treatScreens() + pageScreens()
    let images = try all.map { try render(WindowView(content: $0.1) { _ in }, name: $0.0) }
    #expect(Set(images).count == all.count)
}
