import Foundation
import MacStethoCollector
import MacStethoScreens
import Testing

@MainActor @Test func clickingANewStartupAlertOpensStartup() async {
    let setup = await setUp()
    await choose(setup, .skipOnboarding)
    setup.background.send(.openProblem("startup.new.com.example.photoupdater"))
    await setup.scan.waitForStartup()
    #expect(setup.scan.content().page == .startup)
    #expect(setup.scan.content().startup.selected == "com.example.photoupdater")
}

@MainActor @Test func theStartupAlertSwitchIsLiveAndTheUpdateRowIsNot() async {
    let setup = await setUp()
    await choose(setup, .skipOnboarding)
    let rows = setup.scan.content().background.alertRows
    #expect(
        rows.contains {
            $0.kind == .newStartup && $0.name == "Something new starts with your Mac"
                && $0.note == "A new login or background item." && $0.isOn && $0.isBuilt
        })
    #expect(rows.contains { $0.kind == nil && $0.name == "A new version is ready" && $0.note == "Not built yet." })
}

@Test func aNewStartupAlertNamesTheOwnerOrTheItemAlone() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let owned = Problem(
        id: "startup.new.com.example.photo.updater", kind: .newStartup, subject: "updater", since: now,
        ownerName: "Photo tool", startupSource: .user)
    let alone = Problem(
        id: "startup.new.com.example.diskdriver", kind: .newStartup, subject: "updater", since: now)
    let ownedMessage = AlertWords.message(for: owned, freeBytes: nil, now: now)
    let aloneMessage = AlertWords.message(for: alone, freeBytes: nil, now: now)
    #expect(ownedMessage.title == "Something new starts with your Mac")
    #expect(ownedMessage.text == "Photo tool added updater.")
    #expect(aloneMessage.text == "updater now starts on its own.")
    #expect(!ownedMessage.text.contains("/") && !aloneMessage.text.contains("/"))
    #expect(ownedMessage.id == owned.id)
}
