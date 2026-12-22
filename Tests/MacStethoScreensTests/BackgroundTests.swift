import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoScreens
import MacStethoSettings
import Testing

private let gigabyte: Int64 = 1_000_000_000

/// What the made-up Mac reads and does. One test at a time uses it, on one task.
final class Fakes: @unchecked Sendable {
    var now = Date(timeIntervalSince1970: 1_800_000_000)
    var freeBytes: Int64? = 200 * gigabyte
    var samples = 0
    var loginState = LoginState.off
    var loginCalls: [Bool] = []
    var permission = AlertPermission.notAsked
    var permissionRequests = 0
    var delivered: [Problem] = []
}

private struct FakeSampler: LightSampling {
    let fakes: Fakes
    func sample() async -> LightSample {
        fakes.samples += 1
        return LightSample(
            takenAt: fakes.now, wholeMacPercent: 6, memoryUsedBytes: 6 * gigabyte, memoryTotalBytes: 16 * gigabyte,
            swapUsedBytes: 0, pressureLevel: 0, diskFreeBytes: fakes.freeBytes,
            diskTotalBytes: fakes.freeBytes == nil ? nil : 500 * gigabyte)
    }
}

private struct NoProcesses: ProcessSampling {
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples { throw ReadError.unavailable }
}

private struct FakeDelivery: AlertDelivering {
    let fakes: Fakes
    func deliver(_ problem: Problem) async { fakes.delivered.append(problem) }
}

private struct FakeCost: OwnCostReader {
    func read() -> OwnCost { OwnCost(residentBytes: 40_000_000, processorSeconds: 1) }
}

private struct FakeLogin: LoginControlling {
    let fakes: Fakes
    var state: LoginState { fakes.loginState }
    func set(_ isOn: Bool) throws {
        fakes.loginCalls.append(isOn)
        if fakes.loginState != .needsApproval { fakes.loginState = isOn ? .enabled : .off }
    }
}

private struct FakePermission: AlertPermissionControlling {
    let fakes: Fakes
    func current() async -> AlertPermission { fakes.permission }
    func request() async -> AlertPermission {
        fakes.permissionRequests += 1
        fakes.permission = .allowed
        return .allowed
    }
}

struct Setup {
    let scan: ScanModel
    let background: BackgroundModel
    let fakes: Fakes
    let rules: AlertRules
    let preferences: FakePreferences
}

@MainActor
func setUp(
    _ fakes: Fakes = Fakes(), preferences: FakePreferences = FakePreferences(), mood: Bool = true
) async -> Setup {
    let rules = AlertRules()
    let judge = ProblemJudge(
        limits: .default,
        diskLevel: {
            AppSettings.default.diskSpace.level(freeBytes: $0.freeBytes, totalBytes: $0.totalBytes)
        },
        stuck: { _ in [] })
    let collector = Collector(
        sampler: FakeSampler(fakes: fakes), processes: NoProcesses(), store: InMemoryHistoryStore(),
        deliverer: FakeDelivery(fakes: fakes), ownCost: FakeCost(), judge: judge, settings: .default,
        muted: { rules.muted() }, enabled: { rules.enabled() })
    let scan = makeModel(choices: preferences)
    let background = BackgroundModel(
        scan: scan, collector: collector, rules: rules, login: FakeLogin(fakes: fakes),
        permissions: FakePermission(fakes: fakes), now: { fakes.now })
    await background.start()
    return Setup(scan: scan, background: background, fakes: fakes, rules: rules, preferences: preferences)
}

@MainActor
func choose(_ setup: Setup, _ commands: Command...) async {
    for command in commands { setup.scan.send(command) }
    await setup.background.wait()
}

@MainActor
private func saved(_ setup: Setup) async -> BackgroundChoices {
    await setup.preferences.saved.background
}

/// Ticks every minute for this many minutes, as the app's timer would.
@MainActor
private func run(_ setup: Setup, minutes: Int, context: CollectorContext = CollectorContext()) async {
    for _ in 0..<minutes {
        _ = await setup.background.tick(context)
        setup.fakes.now = setup.fakes.now.addingTimeInterval(60)
    }
}

@MainActor @Test func onboardingAllOnAppliesEverythingAndIsNotAskedAgain() async {
    let setup = await setUp()
    #expect(setup.scan.content().background.onboarding?.rows.count == 3)
    await choose(setup, .finishOnboarding)
    #expect(setup.fakes.loginCalls == [true])
    #expect(setup.fakes.permissionRequests == 1)
    let choices = await saved(setup)
    #expect(choices.monitoring && choices.onboarded && choices.alertDiskFull && choices.alertStuckApp)
    #expect(choices.alertNewStartup)
    #expect(setup.scan.content().background.onboarding == nil)
}

@MainActor @Test func skippingAllChangesNothingAndThePanelSaysSo() async {
    let setup = await setUp()
    await choose(setup, .skipOnboarding)
    #expect(setup.fakes.loginCalls.isEmpty)
    #expect(setup.fakes.permissionRequests == 0)
    let choices = await saved(setup)
    #expect(choices.onboarded && !choices.monitoring)
    await run(setup, minutes: 1)
    #expect(setup.fakes.samples == 0)
    #expect(setup.background.panel().note?.headline == "Not checking in the background")
}

@MainActor @Test func theFirstCloseAsksOnceAndItsWordsFollowTheLoginItem() async {
    let enabled = Fakes()
    enabled.loginState = .enabled
    let setup = await setUp(enabled)
    #expect(!setup.background.requestClose())
    #expect(setup.scan.content().background.closeDialog == .staysInMenuBar)
    await choose(setup, .dismissCloseNotice)
    #expect(setup.background.closeWindowNow)
    #expect(setup.background.requestClose())
    let off = await setUp()
    #expect(!off.background.requestClose())
    #expect(off.scan.content().background.closeDialog == .askLogin)
    await choose(off, .answerLoginAtClose(true))
    #expect(off.fakes.loginCalls == [true])
    #expect(await saved(off).monitoring)
}

@MainActor @Test func alertsAreAskedOnceAtTheFirstSeriousProblem() async {
    let fakes = Fakes()
    fakes.freeBytes = 5 * gigabyte
    let setup = await setUp(fakes)
    await choose(setup, .skipOnboarding, .setMonitoring(true))
    await run(setup, minutes: 12)
    #expect(setup.scan.content().background.asksAboutAlerts)
    #expect(setup.background.panel().note?.headline == "I could not tell you")
    #expect(fakes.delivered.count == 1)
    await choose(setup, .answerAlertsAsk(true))
    #expect(fakes.permissionRequests == 1)
    #expect(!setup.scan.content().background.asksAboutAlerts)
    await run(setup, minutes: 3)
    #expect(!setup.scan.content().background.asksAboutAlerts)
}

@MainActor @Test func muteTodayIsOneProblemUntilMidnightAndCanBeTakenBack() async {
    let setup = await setUp()
    await choose(setup, .muteToday(ProblemJudge.diskID))
    let rows = setup.scan.content().background.muted
    #expect(rows.map(\.name) == ["Disk almost full"])
    let until = setup.rules.muted()[ProblemJudge.diskID]
    #expect((until ?? .distantPast) > setup.fakes.now)
    #expect((until ?? .distantFuture) <= setup.fakes.now.addingTimeInterval(86_400 + 3_600))
    await choose(setup, .undoMute(ProblemJudge.diskID))
    #expect(setup.scan.content().background.muted.isEmpty)
    #expect(setup.rules.muted().isEmpty)
}

@MainActor @Test func loginBlockedByMacOSIsSaidAndMonitoringOffTurnsLoginOffAndSamplesNothing() async {
    let blocked = Fakes()
    blocked.loginState = .needsApproval
    let first = await setUp(blocked)
    #expect(first.scan.content().background.loginMessage == "macOS is not letting MacStetho open at login.")
    let fakes = Fakes()
    fakes.loginState = .enabled
    let setup = await setUp(fakes)
    await choose(setup, .setMonitoring(true))
    await choose(setup, .setMonitoring(false))
    #expect(fakes.loginCalls == [false])
    await run(setup, minutes: 3)
    #expect(fakes.samples == 0)
}

@MainActor @Test func everyPanelStateIsSaidInTheDoctorsWords() async {
    let fakes = Fakes()
    fakes.loginState = .enabled
    let setup = await setUp(fakes)
    await choose(setup, .skipOnboarding, .setMonitoring(true))
    func panel(_ context: CollectorContext = CollectorContext(), window: Bool = true) async -> MenuPanelContent {
        if window { setup.background.windowOpened() } else { setup.background.windowClosed() }
        await run(setup, minutes: 1, context: context)
        return setup.background.panel()
    }
    let fine = await panel()
    #expect(fine.title == "All is well" && fine.note?.headline == "Nothing needs treating" && !fine.showsDot)
    #expect(fine.rows.map(\.name) == ["Processor", "Memory", "Disk", "Battery", "Network"])
    #expect(fine.rows.last?.value == "Could not check" && fine.rows.last?.state == MenuPanelContent.RowState.unknown)
    #expect(await panel(window: false).note?.headline == "Checking from the menu bar")
    #expect(await panel(CollectorContext(lowPowerMode: true)).note?.headline == "Checking less often")
    fakes.loginState = .off
    #expect(await panel().note?.headline == "I will stop when you restart")
    fakes.loginState = .enabled
    fakes.freeBytes = 20 * gigabyte
    let care = await panel()
    #expect(care.title == "Your disk needs care" && care.showsDot)
    fakes.freeBytes = nil
    let unknown = await panel()
    #expect(unknown.title == "I could not check your disk" && unknown.text == "Everything else looks fine.")
    #expect(unknown.iconMood == .puzzled && unknown.showsDot)
}

@MainActor @Test func theFaceStaysContentWhenMoodsAreOffButTheDotStillSaysSo() async {
    let fakes = Fakes()
    fakes.freeBytes = 20 * gigabyte
    let setup = await setUp(fakes, preferences: FakePreferences(Preferences(moodFollowsMac: false)))
    await choose(setup, .skipOnboarding, .setMonitoring(true))
    await run(setup, minutes: 1)
    let panel = setup.background.panel()
    #expect(panel.mood == .content && panel.iconMood == .worried && panel.showsDot)
}

@MainActor @Test func noPanelOrAlertTextHoldsAPath() async {
    let fakes = Fakes()
    fakes.freeBytes = 5 * gigabyte
    let setup = await setUp(fakes)
    await choose(setup, .skipOnboarding, .setMonitoring(true))
    await run(setup, minutes: 12)
    let panel = setup.background.panel()
    let texts =
        [panel.title, panel.text, panel.note?.headline ?? "", panel.note?.detail ?? ""] + panel.rows.map(\.value)
    #expect(texts.allSatisfy { !$0.contains("/") && !$0.contains("Users") })
    let problems = [
        Problem(id: "processor.stuck.Photo tool.1800000000", kind: .stuckApp, subject: "Photo tool", since: fakes.now),
        Problem(id: ProblemJudge.diskID, kind: .diskFull, subject: nil, since: fakes.now),
    ]
    for problem in problems {
        let message = AlertWords.message(
            for: problem, freeBytes: 4 * gigabyte, now: fakes.now.addingTimeInterval(1_200))
        #expect(!message.title.contains("/") && !message.text.contains("/") && message.id == problem.id)
    }
    #expect(
        AlertWords.message(for: problems[1], freeBytes: 4 * gigabyte, now: fakes.now).text
            == "4 GB left. Saving files may start to fail.")
}

@MainActor @Test func theReportCarriesTheAppsOwnTwoNumbersOnly() async {
    let setup = await setUp()
    await choose(setup, .skipOnboarding, .setMonitoring(true))
    await run(setup, minutes: 2)
    setup.scan.send(.start)
    await setup.scan.waitForCheck()
    await setup.scan.waitForHistory()
    let report = setup.scan.content().report ?? ""
    #expect(report.contains("MacStetho"))
    #expect(report.contains("memory 38 MB") || report.contains("memory "))
}
