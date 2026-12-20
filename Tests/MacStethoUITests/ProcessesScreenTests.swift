import Foundation
import MacStethoScreens
import MacStethoUI
import Testing

private typealias Content = ProcessesPageContent
private typealias Advice = ResourcePageContent.Advice

private func row(_ id: String, _ name: String, note: String, processor: String = "3%", memory: String = "0.4 GB")
    -> Content.Row
{
    Content.Row(id: id, name: name, note: note, processor: processor, memory: memory, since: "Today 08:40")
}

private let helpers = [
    row("1", "Made Up Helper (Renderer)", note: "started by Made Up App", processor: "9%", memory: "1.8 GB"),
    row("2", "Made Up Helper (GPU)", note: "started by Made Up App"),
]

private let groups = [
    Content.Group(
        id: "app:Made Up App", name: "Made Up App", note: "2 helpers", processor: "12%", memory: "2.2 GB", isOpen: true,
        children: helpers, moreNote: "6 more helpers"),
    Content.Group(
        id: "macOS", name: "macOS", note: "3 processes, part of macOS", processor: "at least 3%",
        memory: "at least 1.6 GB", isOpen: false, children: []),
]

private let allRows =
    helpers + [row("3", "made-up-hidden", note: "owner not known", processor: "not shown", memory: "not shown")]

private let ports = [
    Content.PortRow(
        id: "4:3000", processKey: "4", port: 3000, name: "made-up-server", note: "no app", since: "3 days ago")
]

private let detail = ResourcePageContent.Detail(
    title: "Made Up Helper (Renderer)", tag: nil, why: "Made up what it is.", note: "Made up why it matters.",
    facts: [
        ResourcePageContent.Fact(label: "Belongs to", value: "Made Up App"),
        ResourcePageContent.Fact(label: "Ports", value: "none"),
    ], isSystem: false, extra: ResourcePageContent.Series(caption: "Memory, from my notes", values: [30, 50, 80, 100]))

private let unknownDetail = ResourcePageContent.Detail(
    title: "made-up-hidden", tag: "Not recognised", why: "I do not know this one.", note: "That is all I can say.",
    facts: [ResourcePageContent.Fact(label: "Belongs to", value: "no app")], isSystem: false)

private func ready(
    _ view: ProcessesView, groups: [Content.Group] = [], rows: [Content.Row] = [], ports: [Content.PortRow] = [],
    detail: ResourcePageContent.Detail? = nil, selected: String? = nil, notice: String? = nil,
    empty: String? = nil, query: String = ""
) -> Content {
    Content(
        state: .ready, title: "Processes: 9 running", subtitle: "Read just now.", view: view, query: query,
        groups: groups, rows: rows, ports: ports, detail: detail,
        advice: Advice(title: "9 processes", text: "Made up text.\nMade up second paragraph."), selected: selected,
        notice: notice, emptyMessage: empty)
}

private func message(_ state: Content.State, title: String) -> Content {
    Content(
        state: state, title: "Processes", subtitle: "Made up.",
        advice: Advice(title: title, text: "Made up text."))
}

private func states() -> [(String, Content)] {
    [
        ("not-read", message(.notRead, title: "Made up not read")),
        ("reading", message(.reading, title: "Made up reading")),
        ("no-permission", message(.couldNotCheck(.permissionDenied), title: "Made up refused")),
        ("not-readable", message(.couldNotCheck(.failed), title: "Made up failed")),
        ("by-app", ready(.byApp, groups: groups)),
        ("all", ready(.all, rows: allRows)),
        ("all-picked", ready(.all, rows: allRows, detail: detail, selected: "1")),
        ("all-unknown", ready(.all, rows: allRows, detail: unknownDetail, selected: "3")),
        ("all-cap-note", ready(.all, rows: allRows, notice: "Showing the 1,000 busiest of 1,340.")),
        ("all-no-match", ready(.all, empty: "Nothing matches that.", query: "zzzz")),
        ("ports", ready(.ports, ports: ports)),
        ("ports-none", ready(.ports, empty: "Nothing listens on a port.")),
    ]
}

private func window(_ content: Content) -> ScreenContent {
    ScreenContent(
        page: .processes, phase: .welcome, subtitle: content.subtitle, chip: "Apple M1", notices: [],
        showsCheckList: false, processes: content)
}

@MainActor @Test func everyProcessesStateDraws() throws {
    let all = states()
    let images = try all.map { try render(WindowView(content: window($0.1)) { _ in }, name: "processes-\($0.0)") }
    #expect(Set(images).count == all.count)
}
