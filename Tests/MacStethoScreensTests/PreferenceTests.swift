import MacStethoSettings
import Testing

@testable import MacStethoScreens

private func home(_ phase: Phase) -> HomeContent? {
    if case .home(let home) = phase { home } else { nil }
}

@MainActor
private func checkedUp(_ model: ScanModel) async {
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    await model.waitForList()
    await model.waitForChoices()
}

@MainActor @Test func turningTheMoodOffChangesTheFaceAndNoneOfTheWords() async throws {
    let model = makeModel(disk: FakeDisk(level: .serious))
    await checkedUp(model)
    let before = try #require(home(model.content().phase))
    #expect(before.mood == .worried)

    model.send(.setMoodFollows(false))
    await model.waitForChoices()
    let after = try #require(home(model.content().phase))
    #expect(after.mood == .content)
    #expect(after.title == before.title)
    #expect(after.speech == before.speech)
    #expect(after.parts == before.parts)
    #expect(model.content().treat.mood == .content)

    let off = FakePreferences(Preferences(moodFollowsMac: false))
    let unchecked = makeModel(disk: FakeDisk(fails: true), choices: off)
    await checkedUp(unchecked)
    #expect(home(unchecked.content().phase)?.mood == .content)

    let store = FakeStore()
    await store.fail(load: true)
    let unreadable = makeModel(store: store, choices: off)
    await checkedUp(unreadable)
    #expect(unreadable.content().ignored.state == .unreadable)
    #expect(unreadable.content().ignored.mood == .content)
}

@MainActor @Test func theLastFlipWinsAndAFailedSaveChangesNothing() async {
    let choices = FakePreferences()
    let model = makeModel(choices: choices)
    await model.open()
    model.send(.setMoodFollows(false))
    model.send(.setMoodFollows(true))
    await model.waitForChoices()
    #expect(model.content().general.moodFollowsMac)
    #expect(await choices.saved.moodFollowsMac)

    await choices.fail(save: true)
    model.send(.setMoodFollows(false))
    await model.waitForChoices()
    #expect(model.content().general.moodFollowsMac)
    #expect(model.content().general.message == "I could not save that, so nothing was changed.")

    await choices.fail()
    model.send(.setMoodFollows(false))
    await model.waitForChoices()
    #expect(!model.content().general.moodFollowsMac)
    #expect(model.content().general.message == nil)
}

@MainActor @Test func aSaveThatWorksClearsTheCouldNotReadMessage() async {
    let unread = "Your saved choices could not be read. The usual ones are in use."
    let choices = FakePreferences()
    await choices.fail(load: true)
    let model = makeModel(choices: choices)
    await model.open()
    await model.waitForChoices()
    #expect(model.content().notices == [unread])
    #expect(model.content().general.message == unread)

    // The user has deleted the damaged file.
    await choices.fail()
    model.send(.setMoodFollows(false))
    await model.waitForChoices()
    #expect(model.content().notices.isEmpty)
    #expect(model.content().general.message == nil)
}

@MainActor @Test(.timeLimit(.minutes(1))) func noResultShowsBeforeTheChoiceIsRead() async {
    let gate = Gate()
    let choices = FakePreferences(Preferences(moodFollowsMac: false), gate: gate)
    let model = makeModel(disk: FakeDisk(level: .serious), choices: choices)
    await model.open()
    model.send(.start)
    await gate.entered()
    // Time enough for the checkup itself to end.
    try? await Task.sleep(for: .milliseconds(200))
    #expect(home(model.content().phase) == nil)

    await gate.open()
    await model.waitForCheck()
    #expect(home(model.content().phase)?.mood == .content)
}

@MainActor @Test func projectFoldersSurviveRestart() async {
    let store = FakePreferences()
    let choices = SavedChoices(store: store)
    choices.setProjectFolders(["Work/Apps", "Sandbox"])
    await choices.wait()
    #expect(choices.current.projectFolders == ["Work/Apps", "Sandbox"])

    let restarted = SavedChoices(store: store)
    restarted.load()
    await restarted.wait()
    #expect(restarted.current.projectFolders == ["Work/Apps", "Sandbox"])
}

@MainActor @Test func nilMeansGuessList() async {
    let choices = SavedChoices(store: FakePreferences())
    choices.load()
    await choices.wait()
    #expect(choices.current.projectFolders == nil)
    #expect(choices.projectFolders == SavedChoices.guessedProjectFolders)
    #expect(SavedChoices.guessedProjectFolders == ["Developer", "Projects", "Code", "Documents/GitHub", "Sites"])

    choices.setProjectFolders(["Sandbox"])
    await choices.wait()
    #expect(choices.projectFolders == ["Sandbox"])
    choices.setProjectFolders(nil)
    await choices.wait()
    #expect(choices.projectFolders == SavedChoices.guessedProjectFolders)
}
