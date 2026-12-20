import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import Testing

@testable import MacStethoScreens

@Test func aLookalikeBorrowsNoExplanation() {
    #expect(KnownProcesses.explanation(name: "launchd", owner: .none, isSystem: false) == nil)
    #expect(KnownProcesses.explanation(name: "launchd", owner: .none, isSystem: true) != nil)
    #expect(KnownProcesses.explanation(name: "zzcloudsync", owner: .none, isSystem: false) == nil)
    #expect(
        KnownProcesses.explanation(
            name: "Code Helper (Renderer)", owner: .app(name: "Slack", isRunning: true), isSystem: false) == nil)
}

@Test func thePageShowsEveryViewFromMadeUpProcesses() {
    let byApp = page(madeUpSnapshot(), view: .byApp, open: ["app:Google Chrome"])
    #expect(byApp.title == "Processes: 9 running")
    #expect(
        byApp.groups.map(\.name) == [
            "Google Chrome", "Visual Studio Code", "macOS", "Not part of an app", "Owner not known",
        ])
    let chrome = byApp.groups[0]
    #expect(chrome.note == "2 helpers" && chrome.isOpen && chrome.processor == "10%" && chrome.memory == "2.1 GB")
    #expect(chrome.children.map(\.note) == ["started by Google Chrome", "started by Google Chrome"])
    let macOS = byApp.groups[2]
    #expect(macOS.note == "3 processes, part of macOS" && macOS.memory == "at least 1.6 GB" && !macOS.isOpen)
    #expect(byApp.groups[4].processor == "not shown" && byApp.groups[4].memory == "not shown")

    let all = page(madeUpSnapshot(), view: .all)
    #expect(all.rows.count == 9 && all.rows.first?.name == "backupd-helper")
    #expect(all.rows.compactMap { $0.name == "node" ? $0.since : nil } == ["3 days ago"])

    let ports = page(madeUpSnapshot(), view: .ports)
    #expect(ports.ports.map(\.port) == [3000, 5432])
    #expect(ports.ports.first?.name == "node" && ports.ports.first?.note == "no app")
    let node = madeUpSnapshot().processes.first { $0.name == "node" }
    #expect(ports.ports.first?.processKey == node?.key && ports.ports.first?.id != node?.key)
    #expect(ports.advice.title == "2 listen on a port")
    #expect(byApp.advice.title == "9 processes")
    #expect(
        byApp.advice.text
            == "3 belong to 2 apps, 3 are part of macOS, 2 belong to no app, and 1 has an owner I could not tell.\n"
            + "2 listen on a port. Pick one and I will tell you what I can.")
}

@Test func aFigureNotReadShowsNotShownAndSortsLast() {
    for sort in [ProcessesSort.processor, .memory, .since] {
        let rows = page(madeUpSnapshot(), view: .all, sort: sort).rows
        let unread = rows.filter { $0.processor == "not shown" }
        #expect(unread.map(\.name).sorted() == ["backupd-helper", "hiddend"])
        #expect(rows.suffix(2).map(\.name).sorted() == ["backupd-helper", "hiddend"])
    }
    let hidden = page(madeUpSnapshot(), view: .all).rows.first { $0.name == "hiddend" }
    #expect(hidden?.processor == "not shown" && hidden?.memory == "not shown" && hidden?.since == "not shown")
    #expect(hidden?.note == "owner not known")
    let byMemory = page(madeUpSnapshot(), view: .all, sort: .memory).rows
    #expect(byMemory.first?.name == "Google Chrome Helper (Renderer)")
    #expect(page(madeUpSnapshot(), view: .all).notice == "Some processes are not shown to apps like me.")
}

@Test func searchIgnoresSpacesAndCaseAndMatchesTheOwningApp() {
    let chrome = page(madeUpSnapshot(), view: .all, query: "CHROME")
    #expect(chrome.rows.map(\.name) == ["Google Chrome Helper (GPU)", "Google Chrome Helper (Renderer)"])
    #expect(chrome.title == "Processes: 2 match \"CHROME\"")
    let spaces = page(madeUpSnapshot(), view: .all, query: "  ")
    #expect(spaces.rows.count == 9 && spaces.title == "Processes: 9 running" && spaces.emptyMessage == nil)
    let byApp = page(madeUpSnapshot(), view: .all, query: " visual ")
    #expect(byApp.rows.map(\.name) == ["Code Helper (Renderer)"])
    let none = page(madeUpSnapshot(), view: .all, query: "zzzz")
    #expect(none.rows.isEmpty && none.emptyMessage == "Nothing matches that.")
    #expect(none.title == "Processes: none match \"zzzz\"")
}

@Test func moreProcessesThanTheCapShowTheCapNote() {
    let many = (1...1_000).map { number in
        made(Int32(number), "worker\(number)", .none, processor: 0, bytes: Int64(number) * 1_048_576)
    }
    let capped = ProcessInventorySnapshot(processes: many, totalFound: 1_340, takenAt: madeUpNow)
    let shown = page(capped, view: .all)
    #expect(shown.rows.count == 1_000)
    #expect(shown.title == "Processes: 1,340 running")
    #expect(shown.notice == "Showing the 1,000 busiest of 1,340.")
    let empty = page(capped, view: .ports)
    #expect(empty.ports.isEmpty && empty.emptyMessage == "Nothing listens on a port.")
}

@Test func aPickIsOnlyTheSameProcess() {
    let first = detailSnapshot(adobeHoursAgo: 3)
    let key = "412-\(Int(madeUpNow.timeIntervalSince1970) - 3 * 3_600)"
    let same = picked(key, in: first)
    #expect(same.selected == key && same.detail?.title == "Adobe Creative Cloud Helper")
    #expect(
        same.detail?.facts.map(\.label) == [
            "Belongs to", "Started by", "Running since", "Processor now", "Memory now", "Ports",
        ])
    #expect(same.detail?.facts.first?.value == "Adobe Creative Cloud, closed")

    let reused = picked(key, in: detailSnapshot(adobeHoursAgo: 1))
    #expect(reused.detail == nil && reused.selected == nil)
    #expect(reused.advice.title == "That one has stopped" && reused.mood == .puzzled)
    #expect(!reused.rows.isEmpty)

    let notes = (0..<3).map { index in savedPoint(index, startedAt: madeUpNow.addingTimeInterval(-3 * 3_600)) }
    let line = picked(key, in: first, history: notes).detail?.extra
    #expect(line?.caption == "Memory, from my notes" && line?.values == [50, 75, 100])
    #expect(picked(key, in: first, history: Array(notes.prefix(2))).detail?.extra == nil)
    let restarted = notes.map { savedPoint(0, startedAt: $0.takenAt) }
    #expect(picked(key, in: first, history: restarted).detail?.extra == nil)
}

@Test func leftBehindNeedsTheCheckup() {
    let snapshot = detailSnapshot(adobeHoursAgo: 3)
    guard let adobe = snapshot.processes.first(where: { $0.id == 412 }) else { return }
    let flagged = picked(adobe.key, in: snapshot, leftovers: ["Adobe Creative Cloud Helper"]).detail
    #expect(flagged?.tag == "Left behind" && flagged?.tagTone == .warning)
    let quiet = picked(adobe.key, in: snapshot).detail
    #expect(quiet?.tag == "Not recognised" && quiet?.why == "I do not know this one.")
    #expect(
        quiet?.note == "It belongs to Adobe Creative Cloud, which is closed, and it has been running for "
            + "less than a day. That is all I can say.")
}

@Test func noTextImpliesAGuess() {
    let snapshot = detailSnapshot(adobeHoursAgo: 3)
    let panels = snapshot.processes.compactMap {
        picked($0.key, in: snapshot, leftovers: ["Adobe Creative Cloud Helper"]).detail
    }
    #expect(panels.count == snapshot.processes.count)
    for panel in panels {
        let texts =
            [panel.title, panel.tag ?? "", panel.why, panel.note] + panel.facts.flatMap { [$0.label, $0.value] }
        for text in texts {
            let lower = text.lowercased()
            #expect(!lower.contains("idle") && !lower.contains("unused") && !lower.contains("growing"))
            #expect(text.range(of: "/[A-Za-z]", options: .regularExpression) == nil)
        }
    }
    let lookalike = panels.first { $0.title == "launchd" }
    #expect(lookalike?.tag == "Not recognised" && lookalike?.tagTone == .warning)
    #expect(
        lookalike?.note == "Its name is the same as a part of macOS, but this one is not part of macOS. "
            + "It belongs to no app.")
    let hidden = panels.first { $0.title == "hiddend" }
    #expect(hidden?.facts.dropFirst(2).allSatisfy { $0.value == "not shown" } == true)
    #expect(hidden?.facts.first?.value == "I could not tell")
    let windows = panels.first { $0.title == "WindowServer" }
    #expect(windows?.tag == "Part of macOS" && windows?.why == "It draws everything on your screen.")
}

// MARK: Made-up processes

private let madeUpNow = Date(timeIntervalSince1970: 1_797_768_000)  // 20 Dec 2026, 12:00 UTC
private let gigabyte = 1_073_741_824.0

private func page(
    _ snapshot: ProcessInventorySnapshot, view: ProcessesView, query: String = "", sort: ProcessesSort = .name,
    open: Set<String> = []
) -> ProcessesPageContent {
    let navigation = ProcessesNavigation(view: view, query: query, sort: sort, openGroups: open)
    return ProcessesContent.page(
        snapshot: snapshot, phase: .ready, navigation: navigation, limits: .default, now: madeUpNow,
        timeZone: TimeZone(identifier: "UTC") ?? .current)
}

private func picked(
    _ key: String, in snapshot: ProcessInventorySnapshot, leftovers: Set<String> = [], history: [HistoryPoint] = []
) -> ProcessesPageContent {
    ProcessesContent.page(
        snapshot: snapshot, phase: .ready, navigation: ProcessesNavigation(view: .all, picked: key),
        now: madeUpNow, timeZone: TimeZone(identifier: "UTC") ?? .current, leftovers: leftovers, history: history)
}

/// The made-up list, with a closed app's helper as number 412 and a process named like launchd that is not macOS.
private func detailSnapshot(adobeHoursAgo: Double) -> ProcessInventorySnapshot {
    let adobe = made(
        412, "Adobe Creative Cloud Helper", .app(name: "Adobe Creative Cloud", isRunning: false),
        hoursAgo: adobeHoursAgo, processor: 97, bytes: memory(0.2))
    let lookalike = made(
        77, "launchd", .none, starter: .unknown, hoursAgo: 14, processor: 0, bytes: 9 * 1_048_576)
    let processes = madeUpSnapshot().processes + [adobe, lookalike]
    return ProcessInventorySnapshot(processes: processes, totalFound: processes.count, takenAt: madeUpNow)
}

/// A saved checkup holding the Adobe helper with 100, 150, then 200 MB.
private func savedPoint(_ index: Int, startedAt: Date) -> HistoryPoint {
    let saved = HistoryProcess(
        name: "Adobe Creative Cloud Helper", startedAt: startedAt, ownerName: "Adobe Creative Cloud", percent: 97,
        bytes: Int64(100 + index * 50) * 1_048_576, port: nil)
    return HistoryPoint(
        takenAt: madeUpNow.addingTimeInterval(Double(index - 3) * 600), readings: [], processes: [saved])
}

private func made(
    _ id: Int32, _ name: String, _ owner: OwnerApp, system: Bool = false, starter: ProcessStarter = .launchd,
    hoursAgo: Double = 3, processor: Double? = 0, bytes: Int64?, ports: [Int] = []
) -> InventoryProcess {
    InventoryProcess(
        id: id, name: name, owner: owner, isSystem: system, starter: starter,
        startedAt: madeUpNow.addingTimeInterval(-hoursAgo * 3_600), processorPercent: processor, memoryBytes: bytes,
        listeningPorts: ports)
}

private func memory(_ amount: Double) -> Int64 {
    Int64(amount * gigabyte)
}

private func madeUpSnapshot() -> ProcessInventorySnapshot {
    let chrome = OwnerApp.app(name: "Google Chrome", isRunning: true)
    let code = OwnerApp.app(name: "Visual Studio Code", isRunning: true)
    let byChrome = ProcessStarter.process(name: "Google Chrome")
    let hidden = InventoryProcess(
        id: 900, name: "hiddend", owner: .unknown, isSystem: false, starter: .unknown, startedAt: nil,
        processorPercent: nil, memoryBytes: nil, listeningPorts: nil)
    let processes = [
        made(101, "Google Chrome Helper (Renderer)", chrome, starter: byChrome, processor: 9, bytes: memory(1.8)),
        made(102, "Google Chrome Helper (GPU)", chrome, starter: byChrome, processor: 1, bytes: memory(0.3)),
        made(201, "Code Helper (Renderer)", code, processor: 6, bytes: memory(1.3)),
        made(1, "kernel_task", .none, system: true, hoursAgo: 4, processor: 4, bytes: memory(1.2)),
        made(301, "WindowServer", .none, system: true, hoursAgo: 4, processor: 3, bytes: memory(0.4)),
        made(
            401, "node", .none, starter: .process(name: "zsh"), hoursAgo: 72, processor: 1, bytes: memory(1.1),
            ports: [3000]),
        made(402, "postgres", .none, hoursAgo: 288, processor: 0, bytes: 48 * 1_048_576, ports: [5432]),
        InventoryProcess(
            id: 302, name: "backupd-helper", owner: .none, isSystem: true, starter: .launchd, startedAt: nil,
            processorPercent: nil, memoryBytes: nil, listeningPorts: nil),
        hidden,
    ]
    return ProcessInventorySnapshot(processes: processes, totalFound: processes.count, takenAt: madeUpNow)
}
