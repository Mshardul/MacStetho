import Foundation
import MacStethoCore
import MacStethoTreatment
import Testing

private func item(_ name: String, _ risk: Risk, finding: String = "dev", method: RemovalMethod = .delete)
    -> CleanupItem
{
    CleanupItem(
        findingID: finding, name: name, bytes: 100, risk: risk, method: method,
        location: CleanupLocation(url: URL(filePath: "/Users/example/Developer/\(name)")))
}

@Test func allSafeNeverIncludesCarefulOrRisky() {
    let items = [item("a", .safe), item("b", .careful), item("c", .risky), item("d", .safe)]
    #expect(Selecting.allSafe(from: items).map(\.name) == ["a", "d"])
}

@Test func riskyNeedsSecondConfirmation() {
    let safe = item("a", .safe)
    let risky = item("c", .risky)
    let one = makePlan(choosing: [safe.id], from: [safe, risky], ignored: [])
    #expect(one.confirmation == .one)
    #expect(one.items == [safe])
    let two = makePlan(choosing: [safe.id, risky.id], from: [safe, risky], ignored: [])
    #expect(two.confirmation == .second)
    #expect(two.totalBytes == 200)
}

@Test func trashBytesCountOnlyTrashedItems() {
    let gone = item("a", .safe)
    let moved = item("b", .careful, method: .trash)
    let plan = makePlan(choosing: [gone.id, moved.id], from: [gone, moved], ignored: [])
    #expect(plan.toTrashBytes == 100)
    #expect(plan.totalBytes == 200)
}

@Test func ignoredFindingsAreDropped() {
    let kept = item("a", .safe, finding: "dev")
    let dropped = item("b", .safe, finding: "other")
    let plan = makePlan(choosing: [kept.id, dropped.id], from: [kept, dropped], ignored: ["other"])
    #expect(plan.items == [kept])
}
