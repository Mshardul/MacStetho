import Foundation
import MacStethoScreens
import MacStethoUI
import Testing

private typealias Panel = MenuPanelContent

private func rows(_ disk: Panel.RowState = .fine, value: String = "98 GB free") -> [Panel.Row] {
    [
        Panel.Row(name: "Processor", value: "6%", state: .fine), Panel.Row(name: "Memory", value: "38%", state: .fine),
        Panel.Row(name: "Disk", value: value, state: disk),
        Panel.Row(name: "Battery", value: "Could not check", state: .unknown),
        Panel.Row(name: "Network", value: "Not built yet", state: .none),
    ]
}

private func panel(
    _ mood: Mood = .content, title: String = "All is well", note: Panel.Note? = nil, progress: Double? = nil,
    disk: Panel.RowState = .fine
) -> Panel {
    Panel(
        iconMood: mood, mood: mood, title: title, text: "Checked 2 minutes ago.", rows: rows(disk), note: note,
        progress: progress)
}

private func panels() -> [(String, Panel)] {
    let care = Panel.Note(headline: "Disk needs care", detail: "Open MacStetho to see why.")
    return [
        (
            "panel-fine",
            panel(note: Panel.Note(headline: "Nothing needs treating", detail: "I will say if that changes."))
        ),
        ("panel-care", panel(.worried, title: "Your disk needs care", note: care, disk: .bad)),
        ("panel-many", panel(.pleading, title: "Three things hurt", note: care, disk: .bad)),
        ("panel-unknown", panel(.puzzled, title: "I could not check your disk", disk: .unknown)),
        ("panel-checking", panel(progress: 0.62)),
        (
            "panel-monitoring-off",
            panel(note: Panel.Note(headline: "Not checking in the background", detail: "You chose not to."))
        ),
    ]
}

private func alertRows(disk: Bool = true, stuck: Bool = true) -> [BackgroundContent.AlertRow] {
    [
        .init(kind: .diskFull, name: "Disk almost full", note: "Saving files may start to fail.", isOn: disk),
        .init(kind: .stuckApp, name: "An app is stuck", note: "High processor use that does not stop.", isOn: stuck),
        .init(
            kind: .newStartup, name: "Something new starts with your Mac", note: "A new login or background item.",
            isOn: true),
        .init(kind: nil, name: "A new version is ready", note: "Not built yet.", isOn: false),
    ]
}

private func window(
    _ page: Page = .settings, tab: SettingsTab = .general, background: BackgroundContent
) -> ScreenContent {
    ScreenContent(
        page: page, phase: .welcome, subtitle: "Made up.", chip: "Apple M1", notices: [], showsCheckList: false,
        settingsTab: tab, background: background)
}

private func windows() -> [(String, ScreenContent)] {
    let draft: [OnboardingSwitch: Bool] = [.monitoring: true, .login: true, .alerts: true]
    let rows = alertRows()
    let muted = [BackgroundContent.MutedRow(id: "processor.stuck.Photo tool.1", name: "Photo tool is stuck")]
    return [
        ("onboarding", window(.scan, background: BackgroundContent(onboarding: OnboardingContent(draft: draft)))),
        (
            "onboarding-all-off",
            window(.scan, background: BackgroundContent(onboarding: OnboardingContent(draft: [:])))
        ),
        ("close-login-on", window(.scan, background: BackgroundContent(closeDialog: .staysInMenuBar))),
        ("close-login-off", window(.scan, background: BackgroundContent(closeDialog: .askLogin))),
        ("alerts-ask", window(.scan, background: BackgroundContent(asksAboutAlerts: true))),
        ("settings-general-monitoring", window(background: BackgroundContent(monitoring: true, login: .enabled))),
        ("settings-general-monitoring-off", window(background: BackgroundContent())),
        (
            "settings-general-login-blocked",
            window(background: BackgroundContent(monitoring: true, login: .needsApproval))
        ),
        ("settings-alerts", window(tab: .alerts, background: BackgroundContent(alertRows: rows))),
        ("settings-alerts-muted", window(tab: .alerts, background: BackgroundContent(alertRows: rows, muted: muted))),
        (
            "settings-alerts-blocked",
            window(tab: .alerts, background: BackgroundContent(permission: .refused, alertRows: rows))
        ),
        (
            "settings-alerts-all-off",
            window(tab: .alerts, background: BackgroundContent(alertRows: alertRows(disk: false, stuck: false)))
        ),
    ]
}

@MainActor @Test func everyBackgroundScreenDraws() throws {
    let screens = windows()
    let images = try screens.map { try render(WindowView(content: $0.1) { _ in }, name: $0.0) }
    let drawn = try panels().map { try render(MenuPanelView(content: $0.1) { _ in }, name: $0.0) }
    #expect(Set(images).count == screens.count)
    #expect(Set(drawn).count == panels().count)
}

@MainActor @Test func theMenuIconDrawsEveryFaceInColourAndGrey() throws {
    var images = Set<Data>()
    for mood in [Mood.content, .worried, .pleading, .puzzled] {
        for grey in [false, true] {
            images.insert(try render(MenuIconView(mood: mood, isGrey: grey, size: 66), name: "icon-\(mood)-\(grey)"))
        }
    }
    #expect(images.count == 8)
}
