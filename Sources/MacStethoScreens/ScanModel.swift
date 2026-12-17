import Foundation
import MacStethoCore
import MacStethoEngine
import MacStethoSettings
import Observation

/// The state behind the window: what is on screen and the checkup that is running.
@MainActor @Observable
public final class ScanModel {
    /// Where the Scan page is. Home is worked out from the last run each time it is shown.
    private enum Stage {
        case welcome
        case checking(progress: Double)
        case home
    }

    private var navigation = Navigation()
    private var stage = Stage.welcome
    private var notices: [String] = []
    private var machine: Machine?
    private var lastRun: CheckupRun?

    @ObservationIgnored private var settings = AppSettings.default
    @ObservationIgnored private var run: Task<Void, Never>?
    /// Goes up on each start and stop, so late news from an older run is dropped.
    @ObservationIgnored private var runNumber = 0
    @ObservationIgnored private var ended = 0
    @ObservationIgnored private var askedForSaved = false

    private let ignored: IgnoreList
    private let choices: SavedChoices
    private let engine = CheckupEngine(checks: [])
    private let loadSettings: @Sendable (LastWorking) -> LoadedSettings
    private let makeChecks: @Sendable (AppSettings) -> [any Check]
    private let reader: any MachineReading
    private let hold: Duration
    private let now: @Sendable () -> Date

    /// A model that reads settings, builds checks, reads the machine and keeps the ignore list
    /// and the choices made on screen through what it is given.
    public init(
        settings: @escaping @Sendable (LastWorking) -> LoadedSettings,
        checks: @escaping @Sendable (AppSettings) -> [any Check],
        machine: any MachineReading,
        ignored: any IgnoreStoring,
        preferences: any PreferenceStoring,
        minimumCheckingTime: Duration = .seconds(1),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        loadSettings = settings
        makeChecks = checks
        reader = machine
        self.ignored = IgnoreList(store: ignored)
        choices = SavedChoices(store: preferences)
        hold = minimumCheckingTime
        self.now = now
    }

    /// Reads the settings, what the app has saved and the machine, at launch.
    public func open() async {
        reloadSettings()
        loadSavedOnce()
        machine = try? await reader.machine()
    }

    /// Does what the user asked. What needs the Mac itself is left to the app.
    public func send(_ command: Command) {
        switch command {
        case .start: start()
        case .stop: stop()
        case .ignore(let id): ignore(id)
        case .stopIgnoring(let id): ignored.stopIgnoring(id: id)
        case .retryList: ignored.load()
        case .startNewList: ignored.startNew()
        case .setMoodFollows(let follows): choices.setMoodFollows(follows)
        default: move(command)
        }
    }

    /// What the window shows now.
    public func content() -> ScreenContent {
        let follows = choices.current.moodFollowsMac
        let processor = resourcePage(.processor)
        let memory = resourcePage(.memory)
        return ScreenContent(
            page: navigation.page, phase: phase, subtitle: subtitle(processor: processor, memory: memory),
            chip: machine?.chip,
            notices: notices + [choices.notice].compactMap { $0 }, showsCheckList: navigation.showsCheckList,
            treat: TreatContent(run: lastRun, list: ignored, chosen: navigation.chosen, moodFollows: follows),
            ignored: IgnoredContent(list: ignored, moodFollows: follows), recordTab: navigation.recordTab,
            settingsTab: navigation.settingsTab,
            general: GeneralContent(moodFollowsMac: follows, message: choices.message ?? choices.notice),
            report: lastRun?.report(machine: machine, list: ignored), processor: processor, memory: memory)
    }

    /// Returns when the saved choices have no work left.
    public func waitForChoices() async {
        await choices.wait()
    }

    /// Returns when no checkup is running.
    public func waitForCheck() async {
        await run?.value
    }

    /// Returns when the ignore list has no work left.
    public func waitForList() async {
        await ignored.wait()
    }

    private var phase: Phase {
        switch stage {
        case .welcome: .welcome
        case .checking(let progress): .checking(progress: progress)
        case .home:
            lastRun.map { .home($0.home(ignored).faced(following: choices.current.moodFollowsMac)) } ?? .welcome
        }
    }

    private func resourcePage(_ page: Page) -> ResourcePageContent {
        var isChecking = false
        if case .checking = stage { isChecking = true }
        return ResourcePageContent(
            page: page, run: lastRun, isChecking: isChecking, list: ignored, picked: navigation.picked, now: now(),
            moodFollows: choices.current.moodFollowsMac)
    }

    private func subtitle(processor: ResourcePageContent, memory: ResourcePageContent) -> String {
        switch navigation.page {
        case .scan: scanSubtitle
        case .processor: processor.subtitle
        case .memory: memory.subtitle
        case .treat: "What the last checkup found."
        case .record where navigation.recordTab == .report:
            "This is the exact text. File, folder, project, tab and site names are never in it."
        default: ""
        }
    }

    private var scanSubtitle: String {
        switch stage {
        case .welcome: return "Nothing has been checked yet."
        case .checking: return "You can keep working."
        case .home:
            let age = lastRun?.checkedAt.map { Format.checkedAgo(seconds: now().timeIntervalSince($0)) }
            return [machine.map(Format.machine), age].compactMap { $0 }.joined(separator: " ")
        }
    }

    private func reloadSettings() {
        let loaded = loadSettings(
            LastWorking(diskSpace: settings.diskSpace, processor: settings.processor, memory: settings.memory))
        settings = loaded.settings
        notices = loaded.problems.map(\.notice)
    }

    private func loadSavedOnce() {
        guard !askedForSaved else { return }
        askedForSaved = true
        ignored.load()
        choices.load()
    }

    private func ignore(_ id: String) {
        guard let found = lastRun?.find(id) else { return }
        ignored.ignore(found.finding, checkID: found.checkID, date: now())
    }

    private func start() {
        if case .checking = stage { return }
        reloadSettings()
        loadSavedOnce()
        navigation.showsCheckList = false
        // Process numbers are reused, so a panel must not outlive the list it was opened from.
        navigation.picked = nil
        let checks = makeChecks(settings)
        let disabled = settings.disabledChecks
        // With nothing to check, the checking screen would claim a check that never happens.
        guard checks.contains(where: { !disabled.contains($0.id) }) else {
            let results = CheckupResults(results: [])
            show(CheckupRun(results: results, checks: checks, disabled: disabled, checkedAt: nil))
            return
        }
        runNumber += 1
        ended = 0
        stage = .checking(progress: 0)
        let number = runNumber
        let previous = run
        run = Task {
            // A stopped run ends at once; the engine takes one run at a time.
            await previous?.value
            await checkUp(checks, disabled: disabled, number: number)
        }
    }

    private func stop() {
        guard case .checking = stage else { return }
        runNumber += 1
        run?.cancel()
        stage = lastRun == nil ? .welcome : .home
    }

    private func checkUp(_ checks: [any Check], disabled: Set<String>, number: Int) async {
        let clock = ContinuousClock()
        let began = clock.now
        await engine.replace(checks: checks, disabled: disabled)
        let total = checks.count { !disabled.contains($0.id) }
        let results = await engine.run { _ in
            Task { @MainActor in self.advance(run: number, of: total) }
        }
        try? await Task.sleep(until: began + hold, clock: clock)
        // No result is shown before what was saved is read, so nothing ignored and no
        // unwanted face flashes up.
        await ignored.wait()
        await choices.wait()
        guard !Task.isCancelled, number == runNumber else { return }
        guard let results else {
            stage = lastRun == nil ? .welcome : .home
            return
        }
        show(CheckupRun(results: results, checks: checks, disabled: disabled, checkedAt: now()))
        // After showing, so a Stop can no longer discard a run the list was already changed for.
        ignored.reconcile(results)
    }

    private func show(_ finished: CheckupRun) {
        lastRun = finished
        navigation.picked = nil
        stage = .home
        ignored.dismissMessage()
    }

    private func move(_ command: Command) {
        // A message about one page's action would be out of place on the next.
        if case .select = command {
            ignored.dismissMessage()
            choices.dismissMessage()
        }
        navigation.apply(command)
    }

    private func advance(run number: Int, of total: Int) {
        guard number == runNumber, case .checking = stage else { return }
        ended += 1
        stage = .checking(progress: Double(ended) / Double(total))
    }
}
