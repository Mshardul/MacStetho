import Foundation
import MacStethoScreens
import MacStethoUI
import Testing

private typealias Content = StartupPageContent
private typealias Advice = ResourcePageContent.Advice
private typealias Fact = ResourcePageContent.Fact

private let rows = [
    Content.Row(
        id: "made.up.updater", name: "madeupupdater", note: "Made Up App", memory: "80 MB", isOn: true,
        canSwitch: true),
    Content.Row(
        id: "made.up.helper", name: "madeuphelper", note: "no app, its program is not on this Mac",
        memory: "not running",
        isOn: false, canSwitch: true),
    Content.Row(
        id: "made.up.driver", name: "madeupdriverd", note: "owner not known", memory: "not shown", isOn: true,
        canSwitch: false),
]

private let facts = [Fact(label: "Belongs to", value: "Made Up App"), Fact(label: "Starts", value: "for you")]

private func panel(switchable: Bool = true, isOn: Bool = true) -> Content.Panel {
    Content.Panel(
        title: "madeupupdater", tag: "Careful", why: "I do not know this one.",
        lose: switchable ? "Made up text about what is lost." : "", facts: facts,
        instructions: switchable ? nil : "Made up instructions.",
        status: switchable && !isOn ? "Made up still runs." : nil,
        canSwitchOff: switchable && isOn, canSwitchOn: switchable && !isOn)
}

private func ready(
    selected: String? = nil, panel: Content.Panel? = nil, notices: [String] = ["Made up note."],
    dialog: Content.Dialog? = nil, empty: String? = nil
) -> Content {
    Content(
        state: .ready, title: "Startup: 3 things start on their own", subtitle: "Made up.",
        rows: empty == nil ? rows : [], selected: selected, panel: panel,
        advice: Advice(title: "What starts on its own", text: "Made up text.\nMade up second paragraph."),
        notices: notices, dialog: dialog, emptyMessage: empty)
}

private func message(_ state: Content.State, title: String) -> Content {
    Content(state: state, title: "Startup", subtitle: "Made up.", advice: Advice(title: title, text: "Made up text."))
}

private func states() -> [(String, Content)] {
    [
        ("not-read", message(.notRead, title: "Made up not read")),
        ("reading", message(.reading, title: "Made up reading")),
        ("no-permission", message(.couldNotCheck(.permissionDenied), title: "Made up refused")),
        ("not-readable", message(.couldNotCheck(.failed), title: "Made up failed")),
        ("list", ready()),
        ("picked", ready(selected: "made.up.updater", panel: panel())),
        ("picked-off", ready(selected: "made.up.helper", panel: panel(isOn: false))),
        ("picked-all-users", ready(selected: "made.up.driver", panel: panel(switchable: false))),
        (
            "asking",
            ready(
                dialog: Content.Dialog(
                    title: "Switch off madeupupdater?", text: "Made up text about what is lost.", confirm: "Switch off",
                    cancel: "Keep it on"))
        ),
        ("failed", ready(notices: ["Made up could not switch.", "Made up note."])),
        ("nothing-found", ready(empty: "Made up nothing found.")),
    ]
}

@MainActor @Test func everyStartupStateDraws() throws {
    let all = states()
    let images = try all.map { name, content in
        let window = ScreenContent(
            page: .startup, phase: .welcome, subtitle: content.subtitle, chip: "Apple M1", notices: [],
            showsCheckList: false, startup: content)
        return try render(WindowView(content: window) { _ in }, name: "startup-\(name)")
    }
    #expect(Set(images).count == all.count)
}
