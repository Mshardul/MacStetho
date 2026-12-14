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
    .checked([Finding(id: "diskSpace.startupDisk", area: .disk, level: level, explanation: "Made up.")])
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

@MainActor @Test func everyScreenDraws() throws {
    let all = screens()
    let images = try all.map { try render(WindowView(content: $0.1) { _ in }, name: $0.0) }
    #expect(Set(images).count == all.count)
}
