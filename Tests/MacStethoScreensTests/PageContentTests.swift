import Foundation
import MacStethoCore
import MacStethoScreens
import MacStethoSettings
import Testing

private let diskID = "diskSpace.startupDisk"

private func entry(_ level: Level) -> IgnoredFinding {
    IgnoredFinding(
        id: diskID, checkID: "diskSpace", title: "Startup disk running low", level: level,
        date: Date(timeIntervalSince1970: 0))
}

@MainActor
private func checked(_ disk: FakeDisk, store: FakeStore = FakeStore()) async -> ScanModel {
    let model = makeModel(disk: disk, store: store)
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    return model
}

private func diskState(_ phase: Phase) -> PartState? {
    if case .home(let home) = phase { home.parts[2].state } else { nil }
}

@MainActor @Test func aFindingIsListedOnTreat() async {
    let model = await checked(FakeDisk(level: .needsAttention))
    model.send(.choose(diskID))
    model.send(.select(.treat))
    let content = model.content()
    #expect(content.title == "Prescription")
    #expect(content.subtitle == "What the last checkup found.")
    #expect(content.treat.items.map(\.summary) == ["98 GB free of 256"])
    #expect(content.treat.selected == diskID)
    #expect(content.treat.empty == nil)
    #expect(content.treat.canIgnore)
}

@MainActor @Test func ignoringAFindingEmptiesTreatAndUpdatesHome() async {
    let model = await checked(FakeDisk(level: .needsAttention))
    model.send(.ignore(diskID))
    await model.waitForList()
    let content = model.content()
    #expect(content.treat.empty == .allIgnored)
    #expect(diskState(content.phase) == .ignored)
    #expect(content.report?.contains("1 finding") == true)
    #expect(content.ignored.rows.map(\.note) == ["ignored on 1970-01-01"])
}

@MainActor @Test func stopIgnoringBringsItBack() async {
    let model = await checked(FakeDisk(level: .needsAttention), store: FakeStore([entry(.needsAttention)]))
    #expect(diskState(model.content().phase) == .ignored)
    model.send(.stopIgnoring(diskID))
    await model.waitForList()
    #expect(diskState(model.content().phase) == .strained)
    #expect(model.content().treat.items.count == 1)
}

@MainActor @Test(.timeLimit(.minutes(1))) func anIgnoredWarningNeverFlashesUp() async throws {
    let gate = Gate()
    let store = FakeStore([entry(.needsAttention)], gate: gate)
    let model = makeModel(disk: FakeDisk(level: .needsAttention), store: store)
    model.send(.start)
    await gate.entered()
    try await Task.sleep(for: .milliseconds(100))
    #expect(model.content().phase == .checking(progress: 1))
    await gate.open()
    await model.waitForCheck()
    #expect(diskState(model.content().phase) == .ignored)
}

@MainActor @Test func nothingCheckedYet() async {
    let model = makeModel()
    await model.open()
    #expect(model.content().treat.empty == .notChecked)
    #expect(model.content().report == nil)
}

private let states: [(FakeDisk, TreatContent.Empty)] = [
    (FakeDisk(), .nothingFound), (FakeDisk(fails: true), .couldNotCheck),
]

@MainActor @Test(arguments: states)
func anEmptyTreatSaysWhy(disk: FakeDisk, empty: TreatContent.Empty) async {
    #expect(await checked(disk).content().treat.empty == empty)
}

@MainActor @Test func switchedOffIsNotNothingToTreat() async {
    let settings = AppSettings(disabledChecks: ["diskSpace"])
    let model = makeModel(loaded: LoadedSettings(settings: settings, problems: []))
    model.send(.start)
    #expect(model.content().treat.empty == .switchedOff)
    #expect(model.content().report?.contains("nothing was run") == true)
}

@MainActor @Test func anUnreadableListTurnsIgnoreOff() async {
    let store = FakeStore([entry(.serious)])
    await store.fail(load: true)
    let model = await checked(FakeDisk(level: .serious), store: store)
    #expect(!model.content().treat.canIgnore)
    #expect(model.content().treat.items.count == 1)
    #expect(model.content().ignored.state == .unreadable)
    #expect(model.content().report?.contains("the ignore list has not been read") == true)
}
