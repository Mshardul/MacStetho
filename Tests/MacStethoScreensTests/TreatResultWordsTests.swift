import MacStethoCore
import MacStethoScreens
import MacStethoTreatment
import Testing

private func result(_ content: TreatContent) -> TreatDone? {
    if case .done(let done) = content.step { done } else { nil }
}

@MainActor @Test func trashIsNeverCalledFreed() async throws {
    let npm = madeUpItem("npm cache", finding: "developer.cache.npm", gigabytes: 2.4)
    let scratch = madeUpItem(
        "scratch-tool", finding: "developer.build.other", gigabytes: 1.9, risk: .careful, method: .trash)
    let model = await treatModel([npm, scratch], remover: FakeRemover([npm, scratch]))

    model.send(.togglePick("developer.cache.npm"))
    model.send(.togglePick("developer.build.other"))
    model.send(.review)
    model.send(.confirmTreat)
    await model.waitForTreatment()

    let done = try #require(result(model.content().treat))
    #expect(done.headline == "2.4 GB freed. 1.9 GB waits in the Trash.")
    #expect(done.text == "Your disk should now have about 100.4 GB free. Empty the Trash yourself to get the rest.")
}

@MainActor @Test func aRecordThatStopsIsSaidByName() async throws {
    let items = ["alpha-app", "beta-app", "gamma-app"].map {
        madeUpItem($0, finding: "developer.build.marked", gigabytes: 1)
    }
    // The first append is the start, the second alpha-app's line; beta-app's line cannot be written.
    let model = await treatModel(items, remover: FakeRemover(items), log: FakeActivityLog(failingFrom: 2))

    model.send(.togglePick("developer.build.marked"))
    model.send(.review)
    model.send(.confirmTreat)
    await model.waitForTreatment()

    let done = try #require(result(model.content().treat))
    #expect(done.isPartial)
    #expect(done.headline == "2 of 3 items treated")
    #expect(done.text.contains("I stopped because I could not write to your record."))
    #expect(done.text.contains("beta-app was removed, but it is not in your record."))
    #expect(model.content().subtitle == "Not all of it is in your record.")
    #expect(done.details.map(\.value) == ["Deleted", "Deleted, not in your record", "Not touched"])
}
