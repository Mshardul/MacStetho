import Foundation
import MacStethoCore
import MacStethoScreens
import MacStethoSettings
import Testing

private let day = Date(timeIntervalSince1970: 0)

private func finding(_ level: Level, id: String = "diskSpace.startupDisk") -> Finding {
    Finding(id: id, area: .disk, level: level, title: "Made up", explanation: "Made up.")
}

private func entry(_ level: Level) -> IgnoredFinding {
    IgnoredFinding(id: "diskSpace.startupDisk", checkID: "diskSpace", title: "Made up", level: level, date: day)
}

private func results(_ outcome: CheckOutcome) -> CheckupResults {
    CheckupResults(results: [CheckResult(checkID: "diskSpace", area: .disk, outcome: outcome)])
}

@MainActor
private func loaded(_ store: FakeStore) async -> IgnoreList {
    let list = IgnoreList(store: store)
    list.load()
    await list.wait()
    return list
}

@MainActor @Test func anIgnoreCoversItsLevelAndMilderOnes() async {
    let mild = await loaded(FakeStore([entry(.needsAttention)]))
    #expect(!mild.hides(finding(.serious)))
    let serious = await loaded(FakeStore([entry(.serious)]))
    #expect(serious.hides(finding(.needsAttention)))
}

private let endings: [CheckOutcome] = [.checked([]), .checked([finding(.serious)])]

@MainActor @Test(arguments: endings)
func aGoneOrWorseProblemIsForgotten(outcome: CheckOutcome) async {
    let store = FakeStore([entry(.needsAttention)])
    let list = await loaded(store)
    list.reconcile(results(outcome))
    await list.wait()
    #expect(list.entries.isEmpty)
    #expect(await store.entries.isEmpty)
}

private let silent = [results(.couldNotCheck(.failed)), CheckupResults(results: [])]

@MainActor @Test(arguments: silent)
func aCheckThatDidNotRunForgetsNothing(results: CheckupResults) async {
    let store = FakeStore([entry(.needsAttention)])
    let list = await loaded(store)
    list.reconcile(results)
    await list.wait()
    #expect(list.entries == [entry(.needsAttention)])
    #expect(await store.saves == 0)
}

@MainActor @Test func aFailedSaveKeepsTheFindingShown() async {
    let store = FakeStore()
    let list = await loaded(store)
    await store.fail(save: true)
    list.ignore(finding(.serious), checkID: "diskSpace", date: day)
    await list.wait()
    #expect(!list.hides(finding(.serious)))
    #expect(list.message == "I could not save that, so it is still shown.")
}

@MainActor @Test func twoQuickIgnoresBothSave() async {
    let store = FakeStore()
    let list = await loaded(store)
    list.ignore(finding(.serious, id: "one"), checkID: "diskSpace", date: day)
    list.ignore(finding(.serious, id: "two"), checkID: "diskSpace", date: day)
    await list.wait()
    #expect(await store.entries.map(\.id) == ["one", "two"])
}

@MainActor @Test func anUnreadableListHidesNothingAndSavesNothing() async {
    let store = FakeStore([entry(.serious)])
    await store.fail(load: true)
    let list = await loaded(store)
    #expect(list.state == .unreadable)
    #expect(!list.hides(finding(.serious)))
    list.ignore(finding(.serious), checkID: "diskSpace", date: day)
    list.reconcile(results(.checked([])))
    await list.wait()
    #expect(await store.saves == 0)
}
