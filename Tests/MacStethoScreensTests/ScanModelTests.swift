import MacStethoCore
import MacStethoScreens
import MacStethoSettings
import Synchronization
import Testing

private func isHome(_ phase: Phase) -> Bool {
    if case .home = phase { true } else { false }
}

private func diskState(_ phase: Phase) -> PartState? {
    if case .home(let home) = phase { home.parts[2].state } else { nil }
}

@MainActor @Test func startsAtWelcome() async {
    let model = makeModel()
    await model.open()
    #expect(model.content().phase == .welcome)
    #expect(model.content().title == "Welcome")
}

@MainActor @Test func aCheckupEndsAtHome() async {
    let model = makeModel()
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    #expect(isHome(model.content().phase))
    #expect(model.content().subtitle == "M1, 8 GB. Checked just now.")
}

@MainActor @Test func anUnreadableMachineLeavesOnlyTheTime() async {
    let model = makeModel(machine: FakeMachine(fails: true))
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    #expect(model.content().subtitle == "Checked just now.")
    #expect(model.content().chip == nil)
}

@MainActor @Test func stopRightAfterStartGoesBackToWelcome() async {
    let model = makeModel()
    model.send(.start)
    model.send(.stop)
    await model.waitForCheck()
    #expect(model.content().phase == .welcome)
}

@MainActor @Test(.timeLimit(.minutes(1))) func stopKeepsThePreviousHome() async {
    let gate = Gate()
    await gate.open()
    let model = makeModel(gate: gate)
    model.send(.start)
    await model.waitForCheck()
    let previous = model.content().phase

    await gate.close()
    model.send(.start)
    await gate.entered()
    model.send(.stop)
    #expect(model.content().phase == previous)
    await gate.open()
}

@MainActor @Test(.timeLimit(.minutes(1))) func stopWhileTheScreenIsHeldDiscardsTheRun() async throws {
    let model = makeModel(hold: .seconds(60))
    model.send(.start)
    let ended = Phase.checking(progress: 1)
    for _ in 0..<1000 where model.content().phase != ended {
        try await Task.sleep(for: .milliseconds(5))
    }
    #expect(model.content().phase == ended)
    model.send(.stop)
    await model.waitForCheck()
    #expect(model.content().phase == .welcome)
}

@MainActor @Test func theCheckingScreenIsHeld() async {
    let model = makeModel(hold: .milliseconds(100))
    let clock = ContinuousClock()
    let began = clock.now
    model.send(.start)
    await model.waitForCheck()
    #expect(clock.now - began >= .milliseconds(100))
}

@MainActor @Test(.timeLimit(.minutes(1))) func aSecondStartIsIgnored() async {
    let gate = Gate()
    let model = makeModel(gate: gate)
    model.send(.start)
    await gate.entered()
    #expect(model.content().phase == .checking(progress: 0))
    model.send(.start)
    await gate.open()
    await model.waitForCheck()
    #expect(await gate.passes == 1)
    #expect(diskState(model.content().phase) == .healthy)
}

@MainActor @Test(.timeLimit(.minutes(1))) func startRightAfterStopRunsAgain() async {
    let model = makeModel()
    model.send(.start)
    model.send(.stop)
    model.send(.start)
    await model.waitForCheck()
    #expect(diskState(model.content().phase) == .healthy)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aStuckCheckShowsAsNotChecked() async {
    let gate = Gate()
    let model = makeModel(gate: gate)
    model.send(.start)
    await gate.entered()
    model.send(.stop)
    model.send(.start)
    await model.waitForCheck()
    #expect(diskState(model.content().phase) == .couldNotCheck)
    #expect(await gate.passes == 1)
    await gate.open()
}

private final class Asked: Sendable {
    let limits = Mutex<[LastWorking]>([])
}

@MainActor @Test func theLastWorkingLimitsArePassedBack() async {
    let custom = DiskSpaceLimits(gigabytes: Thresholds(needsAttention: 50, serious: 20))
    let asked = Asked()
    let model = ScanModel(
        settings: { last in
            asked.limits.withLock { $0.append(last) }
            return LoadedSettings(settings: AppSettings(diskSpace: custom), problems: [])
        },
        checks: { _ in [FakeDisk()] }, machine: FakeMachine(), ignored: FakeStore(), preferences: FakePreferences(),
        minimumCheckingTime: .zero)
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    #expect(asked.limits.withLock { $0.map(\.diskSpace) } == [.default, custom])
}

private let problems: [(SettingsProblem, String)] = [
    (.unreadableFile, "Your settings file could not be read. The usual limits are in use."),
    (.unsupportedVersion(2), "Your settings file is in a format I do not know. The usual limits are in use."),
    (.invalidDiskLimits, "The disk limits in your settings file do not make sense. The last working ones are in use."),
    (
        .invalidProcessorLimits,
        "A processor limit in your settings file does not make sense. I used a working one instead."
    ),
    (
        .invalidMemoryLimits,
        "A memory limit in your settings file does not make sense. I used a working one instead."
    ),
    (
        .invalidBatteryLimits,
        "A battery limit in your settings file does not make sense. I used a working one instead."
    ),
    (
        .invalidNetworkLimits,
        "A network limit in your settings file does not make sense. I used a working one instead."
    ),
    (
        .invalidHistoryLimits,
        "A history limit in your settings file does not make sense. I used a working one instead."
    ),
    (.invalidValue("folders"), "“folders” in your settings file is not valid, so I ignored it."),
]

@MainActor @Test(arguments: problems)
func settingsProblemsBecomeNotices(problem: SettingsProblem, text: String) async {
    let model = makeModel(loaded: LoadedSettings(settings: .default, problems: [problem]))
    await model.open()
    #expect(model.content().notices == [text])
}

@MainActor @Test func aDisabledDiskCheckShowsAsSwitchedOff() async {
    let settings = AppSettings(disabledChecks: ["diskSpace"])
    let model = makeModel(loaded: LoadedSettings(settings: settings, problems: []))
    await model.open()
    model.send(.start)
    // Nothing is checked, so neither the checking screen nor a check time is shown.
    #expect(diskState(model.content().phase) == .switchedOff)
    #expect(model.content().subtitle == "M1, 8 GB.")
}

@MainActor @Test func otherPagesShowTheirName() {
    let model = makeModel()
    model.send(.select(.battery))
    #expect(model.content().page == .battery)
    #expect(model.content().title == "Battery")
    #expect(model.content().subtitle == "Not checked yet.")
}

@MainActor @Test func theCheckListOpensAndCloses() {
    let model = makeModel()
    model.send(.showCheckList)
    #expect(model.content().showsCheckList)
    model.send(.hideCheckList)
    #expect(!model.content().showsCheckList)
}
