import Foundation
import MacStethoCore
import MacStethoScreens
import MacStethoTreatment
import MacStethoUI
import SwiftUI
import Testing

private func item(
    _ id: String, _ title: String, _ risk: Risk, bytes: String, picked: Bool = false
) -> TreatItem {
    TreatItem(
        id: id, title: title, summary: bytes, explanation: "Made up explanation.", level: .needsAttention,
        risk: risk, bytes: 1_000_000_000, picked: picked)
}

private let lines = [
    TreatLine(name: "Made up build folders", value: "9.8 GB"),
    TreatLine(name: "Made up npm cache", value: "2.4 GB"),
]

private let items = [
    item("made.build", "Made up build folders", .safe, bytes: "9.8 GB", picked: true),
    item("made.other", "Made up other folders", .careful, bytes: "3.2 GB"),
    item("made.risky", "Made up risky thing", .risky, bytes: "1.0 GB"),
]

private let total = TreatTotal(
    label: "Free space after treatment, once the Trash is emptied", warns: false, freeNow: "15 GB",
    freeAfter: "24 GB", picked: "9.8 GB", canReview: true)

private func confirm(second: String? = nil, sure: Bool = false, mood: Mood = .overjoyed) -> TreatContent.Step {
    .confirming(
        TreatConfirm(
            title: "Made up question?", text: "Made up text.", lines: lines, confirm: "Delete 2 items",
            cancel: "Not now", mood: mood, second: second, secondConfirmed: sure))
}

private func done(partial: Bool) -> TreatContent.Step {
    .done(
        TreatDone(
            isPartial: partial, headline: partial ? "1 of 2 items treated" : "9.8 GB freed.",
            text: "Made up text.", mood: partial ? .worried : .overjoyed, recorded: true, canRetry: partial,
            details: lines, detailsText: "Made up written to your record."))
}

private func treat(
    _ step: TreatContent.Step = .picking, selected: String? = nil, empty: TreatContent.Empty? = nil,
    showingDetails: Bool = false, after: TreatAfter? = nil, problem: String? = nil
) -> ScreenContent {
    let listed = empty == nil && after == nil
    let content = TreatContent(
        items: listed ? items : [], selected: selected, empty: empty, step: step,
        total: listed ? total : nil, chosenItems: selected == nil ? [] : lines, showingDetails: showingDetails,
        canSelectAllSafe: true, afterTreatment: after, listProblem: problem)
    return ScreenContent(
        page: .treat, phase: .welcome, subtitle: content.subtitle, chip: nil, notices: [], showsCheckList: false,
        treat: content)
}

private let progress = TreatProgressWords(
    title: "Made up clearing", text: "1 of 2 items.", fraction: 0.5, stopping: false)

private func states() -> [(String, ScreenContent)] {
    let afterDone = TreatAfter(title: "Made up", text: "Made up.", button: "Run checkup", command: .start)
    return [
        ("picked", treat(selected: "made.build")),
        ("none", treat()),
        ("careful", treat(selected: "made.other")),
        ("review-off", treat(problem: "Made up: I cannot read your ignore list.")),
        ("confirm", treat(confirm())),
        ("confirm-careful", treat(confirm(mood: .attentive))),
        ("confirm-risky", treat(confirm(second: "Made up, are you sure?"))),
        ("confirm-risky-sure", treat(confirm(second: "Made up, are you sure?", sure: true))),
        ("treating", treat(.treating(progress))),
        ("done", treat(done(partial: false))),
        ("after-done", treat(after: afterDone)),
        ("partial", treat(done(partial: true))),
        ("partial-details", treat(done(partial: true), showingDetails: true)),
        ("refused-list", treat(.refused(.ignoreListUnreadable))),
        ("refused-record", treat(.refused(.recordNotWritable))),
        ("clear", treat(empty: .nothingFound)),
    ]
}

@MainActor @Test func everyPrescriptionStateDraws() throws {
    let all = states()
    let images = try all.map { try render(WindowView(content: $0.1) { _ in }, name: "treat-step-\($0.0)") }
    #expect(Set(images).count == all.count)
}

private func foldersWindow(_ folders: [String]) -> ScreenContent {
    ScreenContent(
        page: .settings, phase: .welcome, subtitle: "Made up.", chip: nil, notices: [], showsCheckList: false,
        settingsTab: .folders, projectFolders: ProjectFoldersContent(folders: folders, isGuess: false))
}

@MainActor @Test func projectFoldersDrawListAndEmptyState() throws {
    let some = try render(WindowView(content: foldersWindow(["Made/Up", "Other"])) { _ in }, name: "folders-some")
    let none = try render(WindowView(content: foldersWindow([])) { _ in }, name: "folders-none")
    #expect(some != none)
}
