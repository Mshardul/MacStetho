import Foundation
import MacStethoCore
import MacStethoScreens
import Testing

private let photo = "com.example.photoupdater"
private let printer = "com.example.printerhelper"
private let allUsers = "com.example.chat"
private let daemon = "com.example.diskdriver"

/// A process list where only `photoupdater` runs, holding 80 MB.
private func running() -> FakeInventory {
    let process = InventoryProcess(
        id: 300, name: "photoupdater", owner: .none, isSystem: false, starter: .launchd, startedAt: nodeStart,
        processorPercent: 0, memoryBytes: 83_886_080, listeningPorts: [])
    return FakeInventory(
        snapshot: ProcessInventorySnapshot(processes: [process], totalFound: 1, takenAt: nodeStart))
}

@MainActor
private func opened(
    _ startup: FakeStartup = FakeStartup(), inventory: FakeInventory = running()
) async -> ScanModel {
    let model = makeModel(inventory: inventory, startup: startup)
    await model.open()
    model.send(.select(.startup))
    await model.waitForStartup()
    return model
}

@MainActor @Test func theListSeparatesWhatCanBeSwitched() async {
    let model = await opened()
    let page = model.content().startup
    #expect(page.state == .ready && page.title == "Startup: 4 things start on their own")
    #expect(page.rows.map(\.canSwitch) == [true, true, false, false])
    #expect(page.rows[0].memory != "not running" && page.rows[0].memory != "not shown")
    #expect(page.rows[1].memory == "not running")
    #expect(page.rows[1].note == "no app, its program is not on this Mac")
    #expect(page.notices.last == "Login items added in System Settings by other apps are not shown here.")

    model.send(.startupPick(allUsers))
    let panel = model.content().startup.panel
    #expect(
        panel?.instructions == "Open System Settings, then General, then Login Items. Changing it needs your password.")
    #expect(panel?.canSwitchOff == false && panel?.lose == "")
    model.send(.startupPick(daemon))
    #expect(model.content().startup.panel?.facts.first { $0.label == "Starts" }?.value == "with the Mac")
}

@MainActor @Test func flippingFromTheListAsksAndFromThePanelDoesNot() async {
    let fake = FakeStartup()
    let model = await opened(fake)

    model.send(.startupFlip(id: photo, isOn: false))
    #expect(model.content().startup.dialog?.title == "Switch off photoupdater?")
    #expect(model.content().startup.dialog?.confirm == "Switch off")
    #expect(await fake.switched.isEmpty)

    model.send(.cancelSwitchOff)
    let afterCancel = await fake.switched
    #expect(model.content().startup.dialog == nil && afterCancel.isEmpty)

    model.send(.startupFlip(id: photo, isOn: false))
    model.send(.confirmSwitchOff)
    await model.waitForStartup()
    #expect(await fake.switched == ["\(photo)=false"])
    #expect(model.content().startup.rows[0].isOn == false)

    // Its panel has been shown, so switching on and off again asks nothing.
    model.send(.startupPick(printer))
    model.send(.startupFlip(id: printer, isOn: false))
    #expect(model.content().startup.dialog == nil)
    await model.waitForStartup()
    model.send(.startupFlip(id: photo, isOn: true))
    #expect(model.content().startup.dialog == nil)
    await model.waitForStartup()
    #expect(await fake.switched == ["\(photo)=false", "\(printer)=false", "\(photo)=true"])
}

@MainActor @Test func aSwitchForAnUnknownLabelOrANonUserItemRunsNothing() async {
    let fake = FakeStartup()
    let model = await opened(fake)
    for (id, isOn) in [("com.nobody.listed", true), ("com.nobody.listed", false), (allUsers, false), (daemon, true)] {
        model.send(.startupFlip(id: id, isOn: isOn))
        model.send(.confirmSwitchOff)
        await model.waitForStartup()
    }
    #expect(await fake.switched.isEmpty)
    #expect(model.content().startup.dialog == nil)
    #expect(model.content().startup.notices.first == "I could not switch it on. Nothing was changed.")
}

@MainActor @Test func aFailedSwitchChangesNothingAndSaysSo() async {
    let fake = FakeStartup()
    await fake.fail(switching: true)
    let model = await opened(fake)
    model.send(.startupPick(photo))
    model.send(.startupFlip(id: photo, isOn: false))
    await model.waitForStartup()
    #expect(model.content().startup.rows[0].isOn)
    #expect(model.content().startup.notices.first == "I could not switch it off. Nothing was changed.")

    // A switch that reports success but did not take is caught by reading the list again.
    await fake.fail(ignoring: true)
    model.send(.startupFlip(id: photo, isOn: false))
    await model.waitForStartup()
    #expect(await fake.switched.count == 2)
    #expect(model.content().startup.rows[0].isOn)
    #expect(model.content().startup.notices.first == "I could not switch it off. Nothing was changed.")
}

@MainActor @Test func aFailedProcessReadStillListsEverythingNotShown() async {
    let model = await opened(inventory: FakeInventory(fails: .unavailable))
    let page = model.content().startup
    #expect(page.state == .ready && page.rows.count == 4)
    #expect(page.rows.allSatisfy { $0.memory == "not shown" })
    #expect(page.subtitle == "I could not read what is running, so memory is not shown.")
}

@MainActor @Test func aListThatCannotBeReadSaysSoAndAnUnreadableFileIsOnlyACount() async {
    let refused = FakeStartup()
    await refused.fail(read: .permissionDenied)
    let model = await opened(refused)
    #expect(model.content().startup.state == .couldNotCheck(.permissionDenied))
    #expect(model.content().startup.subtitle == "Nothing was changed.")

    let partly = FakeStartup()
    await partly.setUnreadable(2)
    let other = await opened(partly)
    #expect(other.content().startup.notices.first == "2 files I could not read.")
}

@MainActor @Test func leavingThePageDropsTheListAndALateReadStaysDropped() async {
    let gate = Gate()
    let model = makeModel(startup: FakeStartup(gate: gate))
    await model.open()
    model.send(.select(.startup))
    await gate.entered()
    #expect(model.content().startup.state == .reading)
    model.send(.select(.scan))
    await gate.open()
    await model.waitForStartup()
    #expect(model.content().startup.state == .notRead)
}

@MainActor @Test func noTextHoldsAPathOrAnArgument() async {
    let model = await opened()
    var pages = [model.content().startup]
    for id in [photo, printer, allUsers, daemon] {
        model.send(.startupPick(id))
        pages.append(model.content().startup)
    }
    model.send(.startupPick(nil))
    model.send(.startupFlip(id: photo, isOn: false))
    pages.append(model.content().startup)
    for page in pages {
        var all = [page.title, page.subtitle, page.advice.title, page.advice.text] + page.notices
        all += page.rows.flatMap { [$0.name, $0.note, $0.memory] }
        if let panel = page.panel {
            all += [panel.title, panel.tag, panel.why, panel.lose, panel.instructions ?? "", panel.status ?? ""]
            all += panel.facts.flatMap { [$0.label, $0.value] }
        }
        if let dialog = page.dialog { all += [dialog.title, dialog.text, dialog.confirm, dialog.cancel] }
        for text in all {
            #expect(text.range(of: "/[A-Za-z]", options: .regularExpression) == nil)
            #expect(!text.contains("--"))
        }
    }
}

@MainActor @Test func clickingANewStartupAlertPicksThatItem() async {
    let model = makeModel()
    await model.open()
    model.openStartup(picking: photo)
    await model.waitForStartup()
    #expect(model.content().page == .startup)
    #expect(model.content().startup.selected == photo)
}

@MainActor @Test func aClickPicksTheItemWhenTheReadEndsWithoutATestWait() async {
    let model = makeModel()
    await model.open()
    model.openStartup(picking: photo)
    for _ in 0..<50 {
        if model.content().startup.selected == photo { break }
        await Task.yield()
    }
    #expect(model.content().startup.state == .ready)
    #expect(model.content().startup.selected == photo)
}

@MainActor @Test func aClickAfterTheWindowClosedReadsAgainAndPicks() async {
    let model = makeModel()
    await model.open()
    model.send(.select(.startup))
    await model.waitForStartup()
    model.releaseWindowCaches()
    #expect(model.content().page == .startup)
    #expect(model.content().startup.state == .notRead)
    model.openStartup(picking: photo)
    for _ in 0..<50 {
        if model.content().startup.selected == photo { break }
        await Task.yield()
    }
    #expect(model.content().startup.state == .ready)
    #expect(model.content().startup.selected == photo)
}

@MainActor @Test func clickingWhenTheItemIsGonePicksNothing() async {
    let model = makeModel(startup: FakeStartup(items: madeUpStartupItems().filter { $0.id != photo }))
    await model.open()
    model.openStartup(picking: photo)
    await model.waitForStartup()
    #expect(model.content().startup.state == .ready)
    #expect(model.content().startup.selected == nil)
}

@MainActor @Test func clickingWhenTheReadFailsPicksNothing() async {
    let startup = FakeStartup()
    await startup.fail(read: .unavailable)
    let model = makeModel(startup: startup)
    await model.open()
    model.openStartup(picking: photo)
    await model.waitForStartup()
    #expect(model.content().startup.state == .couldNotCheck(.unavailable))
    #expect(model.content().startup.selected == nil)
}

@MainActor @Test func clickingAnItemThatIsOffStillPicksIt() async {
    let off = StartupItem(
        id: photo, name: "photoupdater", owner: .app(name: "Photo tool", isRunning: false), source: .user,
        isOn: false, programExists: true, executableName: "photoupdater")
    let model = makeModel(startup: FakeStartup(items: [off]))
    await model.open()
    model.openStartup(picking: photo)
    await model.waitForStartup()
    #expect(model.content().startup.selected == photo)
}

@MainActor @Test func aLabelWithDotsIsTheOnePicked() async {
    let dotted = "com.example.photo.updater"
    let item = StartupItem(
        id: dotted, name: "updater", owner: .app(name: "Photo tool", isRunning: false), source: .user, isOn: true,
        programExists: true, executableName: "updater")
    let model = makeModel(startup: FakeStartup(items: [item]))
    await model.open()
    model.openStartup(picking: dotted)
    await model.waitForStartup()
    #expect(model.content().startup.selected == dotted)
}
