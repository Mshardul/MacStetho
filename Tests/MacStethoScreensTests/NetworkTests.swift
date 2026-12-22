import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import Testing

@testable import MacStethoScreens

@MainActor
@Test func healthyRankingMoodTitlePanelAndReportFollow() async {
    let made = healthyNetworkScene()
    await openNetwork(made)
    #expect(made.model.content().network.rows.map(\.name) == ["Browser", "Chat"])
    #expect(made.model.content().network.needsCheck)
    #expect(made.model.content().network.advice.title == "I have not checked the network yet")
    made.model.send(.start)
    await made.model.waitForCheck()
    made.model.send(.select(.network))
    await made.model.waitForNetwork()
    let page = made.model.content().network
    #expect(page.title == "Network: 2.4 MB/s down, 0.8 MB/s up")
    #expect(page.subtitle == "4.1 GB today.")
    #expect(page.rows.map(\.name) == ["Browser", "Chat"])
    #expect(page.advice.title == "Who used the network")
    #expect(page.advice.text.contains("Browser"))
    guard case .home(let home) = made.model.content().phase else {
        Issue.record("expected home")
        return
    }
    #expect(home.parts.map(\.area) == [.processor, .memory, .disk, .battery])
    #expect(home.mood == .content)
    #expect(made.model.content().report?.contains("Network") == true)
    #expect(made.model.content().report?.contains("4.1 GB today") == true)
    #expect(made.model.content().report?.contains("Browser") != true)
}

@MainActor
@Test func leftoverOverTheFloorStrainsMoodAndWarns() async {
    let helper = networkResolved(
        "Photo tool helper", owner: photoClosed, startedAt: networkStarted, received: 640 * networkMegabyte)
    let made = networkScene(
        processes: [networkProcess("Photo tool helper", pid: 21, owner: photoClosed, startedAt: networkStarted)],
        apps: [networkTraffic(pid: 21, received: 640 * networkMegabyte)], ledger: networkSeeded(processes: [helper]))
    await openNetwork(made)
    made.model.send(.start)
    await made.model.waitForCheck()
    made.model.send(.select(.network))
    await made.model.waitForNetwork()
    let page = made.model.content().network
    #expect(page.rows.contains { $0.name == "Photo tool" && $0.tone == .warning })
    #expect(page.rows.contains { $0.note.contains("about") && $0.note.contains("closed") })
    #expect(page.advice.title == "A helper kept using the network")
    guard case .home(let home) = made.model.content().phase else {
        Issue.record("expected home")
        return
    }
    #expect(home.mood == .worried)
    #expect(home.parts.map(\.area) == [.processor, .memory, .disk, .battery])
    let panel = await panelAfterTicks(made.model)
    #expect(panel.rows.last?.state == .warn)
}

@MainActor
@Test func leftoverUnderTheFloorSystemAndBusyOpenAreNotFlagged() async {
    let under = networkResolved(
        "Photo tool helper", owner: photoClosed, startedAt: networkStarted, received: 20 * networkMegabyte)
    let systemOwner = OwnerApp.app(name: "macOS helper", isRunning: false)
    let daemon = networkResolved(
        "nsurlsessiond", owner: systemOwner, isSystem: true, startedAt: networkStarted, received: 80 * networkMegabyte)
    let busy = networkResolved(
        "Browser", owner: browserOwner, startedAt: networkStarted, received: 800 * networkMegabyte)
    let made = networkScene(
        processes: [
            networkProcess("Photo tool helper", pid: 21, owner: photoClosed, startedAt: networkStarted),
            networkProcess("nsurlsessiond", pid: 31, owner: systemOwner, isSystem: true, startedAt: networkStarted),
            networkProcess("Browser", pid: 11, owner: browserOwner, startedAt: networkStarted),
        ],
        apps: [
            networkTraffic(pid: 21, received: 20 * networkMegabyte),
            networkTraffic(pid: 31, received: 80 * networkMegabyte),
            networkTraffic(pid: 11, received: 800 * networkMegabyte),
        ],
        ledger: networkSeeded(processes: [under, daemon, busy]))
    await openNetwork(made)
    made.model.send(.start)
    await made.model.waitForCheck()
    made.model.send(.select(.network))
    await made.model.waitForNetwork()
    #expect(made.model.content().network.rows.allSatisfy { $0.tone != .warning })
    guard case .home(let home) = made.model.content().phase else {
        Issue.record("expected home")
        return
    }
    #expect(home.mood != .worried)
}

@MainActor
@Test func couldNotCheckKeepsTheSplitPageAndPuzzlesMood() async {
    let made = networkScene(
        processes: [networkProcess("Browser", pid: 11, owner: browserOwner, startedAt: networkStarted)],
        apps: [networkTraffic(pid: 11, received: 1_800_000_000)],
        ledger: networkSeeded(processes: [
            networkResolved("Browser", owner: browserOwner, startedAt: networkStarted, received: 1_800_000_000)
        ]),
        connections: [
            11: .sockets([
                NetworkConnection(
                    remoteAddress: networkAddress, remotePort: 443, localPort: 51_000, transport: .tcp)
            ])
        ],
        interfaceError: .permissionDenied)
    await openNetwork(made)
    made.model.send(.networkPick("Browser"))
    made.model.send(.start)
    await made.model.waitForCheck()
    made.model.send(.select(.network))
    await made.model.waitForNetwork()
    made.model.send(.networkPick("Browser"))
    let page = made.model.content().network
    #expect(page.title == "Network: could not check")
    #expect(page.subtitle == "Nothing was changed.")
    #expect(page.advice.title == "I could not check the network")
    #expect(page.detail?.facts.contains { $0.value.contains(networkAddress) } == true)
    guard case .home(let home) = made.model.content().phase else {
        Issue.record("expected home")
        return
    }
    #expect(home.mood == .puzzled)
}

@MainActor
@Test func connectionsShowAddressesLeaveListeningOffAndSayNotShown() async {
    let made = healthyNetworkScene()
    await openNetwork(made)
    made.model.send(.networkPick("Browser"))
    let detail = made.model.content().network.detail
    #expect(detail?.facts.contains { $0.value == "\(networkAddress):443" } == true)
    #expect(detail?.links.contains { if case .showInProcesses = $0 { true } else { false } } == true)
    let text = (detail?.facts.map(\.value) ?? []).joined()
    #expect(!text.contains(networkHost) && !text.contains(networkPath) && !text.contains("listen"))
}

@MainActor
@Test func refusedConnectionsSayNotShown() async {
    let made = networkScene(
        processes: [networkProcess("Browser", pid: 11, owner: browserOwner, startedAt: networkStarted)],
        apps: [networkTraffic(pid: 11, received: 1_800_000_000)],
        ledger: networkSeeded(processes: [
            networkResolved("Browser", owner: browserOwner, startedAt: networkStarted, received: 1_800_000_000)
        ]),
        connections: [11: .notShown])
    await openNetwork(made)
    made.model.send(.networkPick("Browser"))
    #expect(made.model.content().network.detail?.facts.contains { $0.value == "not shown" } == true)
}

@MainActor
@Test func privacyKeepsAddressesOutOfFindingsHistoryAndReport() async {
    let helper = networkResolved(
        "Photo tool helper", owner: photoClosed, startedAt: networkStarted, received: 640 * networkMegabyte)
    let made = networkScene(
        processes: [networkProcess("Photo tool helper", pid: 21, owner: photoClosed, startedAt: networkStarted)],
        apps: [networkTraffic(pid: 21, received: 640 * networkMegabyte)], ledger: networkSeeded(processes: [helper]),
        connections: [
            21: .sockets([
                NetworkConnection(
                    remoteAddress: networkAddress, remotePort: 443, localPort: 51_000, transport: .tcp)
            ])
        ])
    await openNetwork(made)
    made.model.send(.start)
    await made.model.waitForCheck()
    let findings = (made.model.lastRun?.findings ?? []).map { $0.title + $0.explanation }.joined()
    let report = made.model.content().report ?? ""
    let history = made.model.history.points.map { point in
        point.readings.map { "\($0.checkID) \($0.name) \($0.value)" }.joined()
    }.joined()
    let blob = findings + report + history
    #expect(!blob.contains(networkAddress) && !blob.contains(networkHost) && !blob.contains(networkPath))
    #expect(findings.contains("Photo tool"))
}

@MainActor
@Test func incompleteDaySubtitleSaysSo() async {
    let late = networkScene(
        processes: [networkProcess("Browser", pid: 11, owner: browserOwner, startedAt: networkStarted)],
        apps: [networkTraffic(pid: 11, received: 620 * networkMegabyte)],
        ledger: networkSeeded(
            processes: [
                networkResolved(
                    "Browser", owner: browserOwner, startedAt: networkStarted, received: 620 * networkMegabyte)
            ],
            receivedToday: 900 * networkMegabyte, sentToday: 300 * networkMegabyte, firstAt: 3_600),
        now: networkAt(3_720))
    await checkedNetwork(late)
    #expect(late.model.content().network.subtitle.contains("incomplete"))
    #expect(late.model.content().network.advice.text.contains("incomplete"))
}

@MainActor
@Test func noTrafficTodayKeepsTheHeading() async {
    let empty = networkScene(
        processes: [], apps: [], ledger: networkSeeded(processes: [], receivedToday: 0, sentToday: 0))
    await checkedNetwork(empty)
    #expect(empty.model.content().network.listHeading == "Using the network today")
    #expect(empty.model.content().network.emptyMessage == "I have recorded no network use today.")
}

@MainActor
@Test func monitoringOffDoctorSaysSo() async {
    let off = networkScene(
        processes: [networkProcess("Browser", pid: 11, owner: browserOwner, startedAt: networkStarted)],
        apps: [networkTraffic(pid: 11, received: 620 * networkMegabyte)],
        ledger: networkSeeded(
            processes: [
                networkResolved(
                    "Browser", owner: browserOwner, startedAt: networkStarted, received: 620 * networkMegabyte)
            ],
            receivedToday: 900 * networkMegabyte, sentToday: 300 * networkMegabyte))
    await off.model.open()
    let background = await monitoringOff(off.model)
    await checkedNetwork(off)
    #expect(off.model.content().network.advice.text.contains("Monitoring is off"))
    #expect(off.model.content().network.subtitle.contains("incomplete"))
    _ = background
}

@MainActor
private func checkedNetwork(_ scene: NetworkScene) async {
    await openNetwork(scene)
    scene.model.send(.start)
    await scene.model.waitForCheck()
    scene.model.send(.select(.network))
    await scene.model.waitForNetwork()
}

@MainActor
@Test func leavingDropsConnectionsAndClearHistoryClearsTheLedger() async {
    let made = healthyNetworkScene()
    await openNetwork(made)
    made.model.send(.networkPick("Browser"))
    #expect(made.model.content().network.detail != nil)
    made.model.send(.select(.scan))
    #expect(made.model.content().network.detail == nil)
    #expect(!made.ledger.snapshot.rows.isEmpty)
    made.model.send(.clearHistory)
    await made.model.waitForHistory()
    #expect(made.ledger.snapshot.rows.isEmpty)
    #expect(made.file.cleared)
}

@MainActor
@Test func panelShowsTheLiveDownRate() async {
    let made = healthyNetworkScene()
    await made.model.open()
    let panel = await panelAfterTicks(made.model)
    #expect(panel.rows.last?.name == "Network")
    #expect(panel.rows.last?.value == "2.4 MB/s down")
    #expect(panel.rows.last?.value != "Not built yet")
}

@MainActor
private func monitoringOff(_ scan: ScanModel) async -> BackgroundModel {
    let rules = AlertRules()
    let collector = Collector(
        sampler: RateSampler(fakes: PanelFakes()), processes: SilentProcesses(), store: InMemoryHistoryStore(),
        deliverer: SilentDelivery(), ownCost: SilentCost(),
        judge: ProblemJudge(limits: .default, diskLevel: { _ in nil }, stuck: { _ in [] }), settings: .default,
        muted: { rules.muted() }, enabled: { rules.enabled() })
    let background = BackgroundModel(
        scan: scan, collector: collector, rules: rules, login: SilentLogin(), permissions: SilentPermission())
    await background.start()
    background.send(.skipOnboarding)
    background.send(.setMonitoring(false))
    await background.wait()
    return background
}
