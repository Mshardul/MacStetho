import MacStethoCore
import MacStethoScreens
import MacStethoTreatment
import Testing

private let npm = madeUpItem("npm cache", finding: "developer.cache.npm", gigabytes: 2.4)
private let scratch = madeUpItem(
    "scratch-tool", finding: "developer.build.other", gigabytes: 1.9, risk: .careful, method: .trash)
private let titles = ["developer.cache.npm": "npm cache", "developer.build.other": "Other build folders"]

private func confirmation(_ content: TreatContent) -> TreatConfirm? {
    if case .confirming(let confirm) = content.step { confirm } else { nil }
}

private func result(_ content: TreatContent) -> TreatDone? {
    if case .done(let done) = content.step { done } else { nil }
}

@MainActor @Test func safeOnesPickedThenTreatedThroughTheModel() async throws {
    let remover = FakeRemover([npm, scratch])
    let model = await treatModel([npm, scratch], titles: titles, remover: remover)

    model.send(.selectAllSafe)
    let picked = model.content().treat.items.filter(\.picked).map(\.id)
    #expect(picked == ["developer.cache.npm"])

    model.send(.review)
    let confirm = try #require(confirmation(model.content().treat))
    #expect(confirm.title == "Delete 1 item, 2.4 GB?")
    #expect(confirm.lines == [TreatLine(name: "npm cache", value: "2.4 GB")])
    #expect(confirm.confirm == "Delete 1 item")

    model.send(.confirmTreat)
    await model.waitForTreatment()
    let done = try #require(result(model.content().treat))
    #expect(!done.isPartial)
    #expect(done.headline == "2.4 GB freed.")
    #expect(await remover.asked == ["npm cache"])
}

@MainActor @Test func riskyNeedsSecondConfirmationInTheModel() async throws {
    let risky = madeUpItem("old-data", finding: "made.up.risky", gigabytes: 1, risk: .risky, method: .trash)
    let remover = FakeRemover([risky])
    let model = await treatModel([risky], remover: remover)

    model.send(.selectAllSafe)
    #expect(model.content().treat.items.allSatisfy { !$0.picked })

    model.send(.togglePick("made.up.risky"))
    model.send(.review)
    let confirm = try #require(confirmation(model.content().treat))
    #expect(confirm.second != nil)
    #expect(!confirm.canConfirm)

    model.send(.confirmTreat)
    await model.waitForTreatment()
    #expect(confirmation(model.content().treat) != nil)
    #expect(await remover.asked.isEmpty)

    model.send(.setSecondConfirmed(true))
    model.send(.confirmTreat)
    await model.waitForTreatment()
    #expect(result(model.content().treat) != nil)
    #expect(await remover.asked == ["old-data"])
}

@MainActor @Test func ignoredListUnreadableRefusesAndNamesWhy() async throws {
    let store = FakeStore()
    let remover = FakeRemover([npm])
    let model = await treatModel([npm], titles: titles, remover: remover, store: store)

    model.send(.togglePick("developer.cache.npm"))
    model.send(.review)
    // The list becomes unreadable after the dialog was shown: the confirm is the second guard.
    await store.fail(load: true)
    model.send(.retryList)
    try await eventually { !model.content().treat.canIgnore }
    model.send(.confirmTreat)
    await model.waitForTreatment()

    let treat = model.content().treat
    #expect(treat.step == .refused(.ignoreListUnreadable))
    #expect(treat.refusedWords?.title == "I cannot treat anything right now")
    #expect(treat.refusedWords?.text == "I cannot read your ignore list, so I will not remove anything.")
    #expect(model.content().subtitle == "Nothing was changed.")
    #expect(await remover.asked.isEmpty)
}

/// The words of the refused step, when the record cannot be written.
@MainActor
private func refusedWords(_ item: CleanupItem) async -> [String] {
    let model = await treatModel([item], remover: FakeRemover([item]), log: FakeActivityLog(failingFrom: 0))
    model.send(.togglePick(item.findingID))
    model.send(.review)
    model.send(.confirmTreat)
    await model.waitForTreatment()
    #expect(model.content().treat.step == .refused(.recordNotWritable))
    return treatWords(model)
}

@MainActor @Test(.timeLimit(.minutes(1))) func noWordHoldsAPath() async {
    let secret = madeUpItem(
        "secret-project", finding: "developer.build.marked", gigabytes: 3,
        path: "/Users/example/secret-project/.build")
    let other = madeUpItem(
        "other-project", finding: "developer.build.marked", gigabytes: 1, path: "/Users/example/other-project/.build")
    let gate = Gate()
    let model = await treatModel(
        [secret, other], titles: ["developer.build.marked": "Build folders"],
        remover: FakeRemover([secret, other], gate: gate, failing: ["other-project"]))
    var words: [String] = []

    model.send(.choose("developer.build.marked"))
    model.send(.togglePick("developer.build.marked"))
    words += treatWords(model)
    #expect(model.content().treat.chosenItems.map(\.name) == ["secret-project", "other-project"])
    model.send(.review)
    words += treatWords(model)
    model.send(.confirmTreat)
    await gate.entered()
    words += treatWords(model)
    await gate.open()
    await model.waitForTreatment()
    words += treatWords(model)
    model.send(.showTreatDetails)
    words += treatWords(model)

    words += await refusedWords(secret)

    #expect(words.contains { $0.contains("secret-project") })
    let leaked = words.filter { $0.contains("example") || $0.contains("secret-project/") }
    #expect(leaked.isEmpty)
}

@MainActor @Test(.timeLimit(.minutes(1))) func stopTreatingShowsPartlyDone() async throws {
    let first = madeUpItem("alpha-app", finding: "developer.build.marked", gigabytes: 1)
    let second = madeUpItem("beta-app", finding: "developer.build.marked", gigabytes: 2)
    let gate = Gate()
    let remover = FakeRemover([first, second], gate: gate)
    let model = await treatModel([first, second], remover: remover)

    model.send(.togglePick("developer.build.marked"))
    model.send(.review)
    model.send(.confirmTreat)
    await gate.entered()
    guard case .treating(let progress) = model.content().treat.step else {
        Issue.record("Not treating")
        return
    }
    #expect(progress.title == "Clearing alpha-app")
    #expect(progress.text == "1 of 2 items. Stopping keeps what is already done.")

    model.send(.stopTreating)
    await model.waitForStopRequest()
    await gate.open()
    await model.waitForTreatment()

    let done = try #require(result(model.content().treat))
    #expect(done.isPartial)
    #expect(model.content().title == "Treatment partly done")
    #expect(done.headline == "1 of 2 items treated")
    #expect(done.text.contains("You stopped the treatment."))
    #expect(await remover.asked == ["alpha-app"])
    #expect(!model.content().treat.showingDetails)
    model.send(.showTreatDetails)
    #expect(model.content().treat.showingDetails)
    #expect(done.details.map(\.value) == ["Deleted", "Not touched"])
}
