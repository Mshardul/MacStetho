import MacStethoCore
import MacStethoScreens
import MacStethoTreatment
import Testing

private let npmID = "developer.cache.npm"
private let npm = madeUpItem("npm cache", finding: npmID, gigabytes: 2.4)

private func confirmation(_ content: TreatContent) -> TreatConfirm? {
    if case .confirming(let confirm) = content.step { confirm } else { nil }
}

private func result(_ content: TreatContent) -> TreatDone? {
    if case .done(let done) = content.step { done } else { nil }
}

@MainActor @Test func confirmAfterTheFindingsChangedAsksAgain() async throws {
    let source = MadeUpItems([npm])
    let remover = FakeRemover([npm])
    let model = await treatModel([npm], remover: remover, source: source)
    model.send(.togglePick(npmID))
    model.send(.review)
    #expect(confirmation(model.content().treat)?.title == "Delete 1 item, 2.4 GB?")

    // The same place, now a link: Careful and to the Trash. A new checkup shows it before the click.
    source.items = [madeUpItem("npm cache", finding: npmID, gigabytes: 2.4, risk: .careful, method: .trash)]
    model.send(.start)
    await model.waitForCheck()
    model.send(.confirmTreat)
    await model.waitForTreatment()

    #expect(await remover.asked.isEmpty)
    let again = try #require(confirmation(model.content().treat))
    #expect(again.title == "Move 1 item to the Trash?")
    #expect(again.text.hasPrefix("I am not sure these are only leftovers. They go to the Trash"))
}

@MainActor @Test func manyFailuresKeepTheSummaryShort() async throws {
    let names = ["alpha-app", "beta-app", "gamma-app", "delta-app", "epsilon-app"]
    let items = names.map { madeUpItem($0, finding: "developer.build.marked", gigabytes: 1) }
    let model = await treatModel(items, remover: FakeRemover(items, failing: Set(names)))
    model.send(.togglePick("developer.build.marked"))
    model.send(.review)
    model.send(.confirmTreat)
    await model.waitForTreatment()

    let done = try #require(result(model.content().treat))
    #expect(done.text == "5 items could not be removed. Nothing in them was changed.")
    #expect(done.details.count == 5)
    #expect(done.details.allSatisfy { $0.value == "Not removed. Nothing in it was changed." })
}

@MainActor @Test func reviewIsOffWhenTheIgnoreListCannotBeRead() async throws {
    let store = FakeStore()
    let remover = FakeRemover([npm])
    let model = await treatModel([npm], remover: remover, store: store)
    model.send(.togglePick(npmID))
    #expect(model.content().treat.total?.canReview == true)

    await store.fail(load: true)
    model.send(.retryList)
    try await eventually { model.content().treat.listProblem != nil }
    let treat = model.content().treat
    #expect(treat.total?.canReview == false)
    #expect(treat.listProblem == "I cannot read your ignore list, so I will not remove anything.")
    model.send(.review)
    #expect(model.content().treat.step == .picking)

    await store.fail()
    model.send(.retryTreat)
    try await eventually { model.content().treat.total?.canReview == true }
    #expect(model.content().treat.listProblem == nil)
    #expect(await remover.asked.isEmpty)
}

@MainActor @Test func afterDoneNothingOldCanBePickedAgain() async throws {
    let remover = FakeRemover([npm])
    let model = await treatModel([npm], remover: remover)
    model.send(.togglePick(npmID))
    model.send(.review)
    model.send(.confirmTreat)
    await model.waitForTreatment()
    #expect(result(model.content().treat)?.text == "Your disk should now have about 100.4 GB free.")

    model.send(.finishTreat)
    model.send(.selectAllSafe)
    model.send(.togglePick(npmID))
    model.send(.review)
    let after = model.content()
    #expect(after.title == "Prescription")
    #expect(after.subtitle == "Treated just now.")
    let shown = try #require(after.treat.afterTreatment)
    #expect(shown.title == "Run a checkup to see what is left")
    #expect(shown.text == "What I showed you was from before the treatment, so I will not list it again.")
    #expect(shown.button == "Run checkup")
    #expect(shown.command == .start)
    #expect(after.treat.step == .picking)
    #expect(after.treat.items.isEmpty && after.treat.empty == nil && after.treat.total == nil)
    #expect(!after.treat.canSelectAllSafe)
    #expect(await remover.asked == ["npm cache"])

    model.send(shown.command)
    await model.waitForCheck()
    #expect(!model.content().treat.staleSinceTreatment)
    #expect(model.content().treat.canSelectAllSafe)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aCheckupFromDuringTheTreatmentDoesNotBringTheListBack() async {
    let gate = Gate()
    await gate.open()
    let model = await treatModel([npm], remover: FakeRemover([npm]), gate: gate)
    await gate.close()
    model.send(.start)
    await gate.entered()

    model.send(.togglePick(npmID))
    model.send(.review)
    model.send(.confirmTreat)
    await model.waitForTreatment()
    model.send(.finishTreat)
    await gate.open()
    await model.waitForCheck()
    #expect(model.content().treat.staleSinceTreatment)

    model.send(.start)
    await model.waitForCheck()
    #expect(!model.content().treat.staleSinceTreatment)
}

@MainActor @Test(.timeLimit(.minutes(1))) func doubleConfirmStartsOneRun() async {
    let gate = Gate()
    let remover = FakeRemover([npm], gate: gate)
    let model = await treatModel([npm], remover: remover)
    model.send(.togglePick(npmID))
    model.send(.review)
    model.send(.confirmTreat)
    await gate.entered()
    model.send(.confirmTreat)
    await gate.open()
    await model.waitForTreatment()
    #expect(await remover.asked == ["npm cache"])
}

@MainActor @Test func recordNotWritableRefusesAtConfirm() async {
    let remover = FakeRemover([npm])
    let model = await treatModel([npm], remover: remover, log: FakeActivityLog(failingFrom: 0))
    model.send(.togglePick(npmID))
    model.send(.review)
    model.send(.confirmTreat)
    await model.waitForTreatment()

    #expect(model.content().treat.step == .refused(.recordNotWritable))
    #expect(model.content().treat.refusedWords?.title == "I cannot write to your record")
    #expect(await remover.asked.isEmpty)
}
