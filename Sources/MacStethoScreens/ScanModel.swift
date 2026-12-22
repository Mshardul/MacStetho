import Foundation
import MacStethoCore
import MacStethoEngine
import MacStethoHistory
import MacStethoSettings
import MacStethoTreatment
import NetworkCheck
import Observation

/// The state behind the window: what is on screen and the checkup that is running.
@MainActor @Observable
public final class ScanModel {
    /// Where the Scan page is. Home is worked out from the last run each time it is shown.
    enum Stage {
        case welcome
        case checking(progress: Double)
        case home
    }

    var navigation = Navigation()
    var stage = Stage.welcome
    private var notices: [String] = []
    var machine: Machine?
    var lastRun: CheckupRun?

    @ObservationIgnored var settings = AppSettings.default
    @ObservationIgnored private var run: Task<Void, Never>?
    /// Goes up on each start and stop, so late news from an older run is dropped.
    @ObservationIgnored private var runNumber = 0
    @ObservationIgnored private var ended = 0
    @ObservationIgnored private var askedForSaved = false
    @ObservationIgnored var background: BackgroundModel?

    let ignored: IgnoreList
    let choices: SavedChoices
    let history: HistoryKeeper
    let processes: ProcessesKeeper
    let startup: StartupKeeper
    let battery: BatteryKeeper
    let network: NetworkKeeper
    let treatment: TreatKeeper
    let ledger: NetworkLedger
    let interfaces: any InterfaceTrafficReading
    /// The startup item a notification asked to pick, until the page's read ends.
    var pendingStartupPick: String?
    private let engine = CheckupEngine(checks: [])
    private let loadSettings: @Sendable (LastWorking) -> LoadedSettings
    private let makeChecks: @Sendable (AppSettings) -> [any Check]
    private let reader: any MachineReading
    private let hold: Duration
    let now: @Sendable () -> Date

    /// A model that reads settings, builds checks, reads the machine and keeps the ignore list
    /// and the choices made on screen through what it is given.
    public init(
        settings: @escaping @Sendable (LastWorking) -> LoadedSettings,
        checks: @escaping @Sendable (AppSettings) -> [any Check],
        machine: any MachineReading,
        ignored: any IgnoreStoring,
        preferences: any PreferenceStoring,
        history: any HistoryStoring = InMemoryHistoryStore(),
        inventory: any ProcessInventory = NoInventory(),
        startupReader: any StartupReading = NoStartup(),
        startupSwitcher: any StartupSwitching = NoStartup(),
        energy: any EnergyRankingReading = NoEnergyRanking(),
        sleep: any SleepHoldingReading = NoSleepHolding(),
        bluetooth: any BluetoothBatteryReading = NoBluetoothBattery(),
        interfaces: any InterfaceTrafficReading = NoInterfaceTraffic(),
        apps: any AppTrafficReading = NoAppTrafficReading(),
        connections: any ConnectionReading = NoConnections(),
        ledger: NetworkLedger = NetworkLedger(DayLedger(processReadInterval: .seconds(300))),
        ledgerFile: (any DayLedgerClearing)? = nil,
        networkPause: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        treater: Treater? = nil, activity: any ActivityLogging = NoActivityLog(),
        minimumCheckingTime: Duration = .seconds(1),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.ledger = ledger
        self.interfaces = interfaces
        self.history = HistoryKeeper(store: history, now: now, ledger: ledger, ledgerFile: ledgerFile)
        processes = ProcessesKeeper(inventory: inventory)
        startup = StartupKeeper(reader: startupReader, switcher: startupSwitcher, inventory: inventory)
        battery = BatteryKeeper(energy: energy, sleep: sleep, bluetooth: bluetooth)
        network = NetworkKeeper(
            interfaces: interfaces, apps: apps, connections: connections, inventory: inventory, ledger: ledger,
            now: now, pause: networkPause)
        loadSettings = settings
        makeChecks = checks
        reader = machine
        let list = IgnoreList(store: ignored)
        self.ignored = list
        treatment = TreatKeeper(treater: treater, activity: activity, ignored: list, now: now)
        choices = SavedChoices(store: preferences)
        hold = minimumCheckingTime
        self.now = now
    }
}

extension ScanModel {
    /// Reads the settings, what the app has saved and the machine, at launch.
    public func open() async {
        reloadSettings()
        loadSavedOnce()
        machine = try? await reader.machine()
        await history.read(keepDays: settings.history.keepDays)
    }

    /// Lets the background model handle its own commands, and read this model's choices and last checkup.
    public func attach(_ background: BackgroundModel) {
        self.background = background
    }

    /// Reads what the user chose, once. The window does it when it opens; the menu bar item needs it at launch.
    public func loadSaved() async {
        loadSavedOnce()
        await choices.wait()
    }

    /// Lets go of what only an open window needs: the saved checkups loaded for the graphs.
    public func releaseWindowCaches() {
        history.release()
        processes.release()
        startup.release()
        battery.release()
        network.release()
    }

    /// Does what the user asked. What needs the Mac itself is left to the app.
    public func send(_ command: Command) {
        if command.isBackground {
            background?.send(command)
            return
        }
        switch command {
        case .start: start()
        case .stop: stop()
        case .ignore, .stopIgnoring, .retryList, .startNewList: changeIgnoreList(command)
        case .setMoodFollows(let follows): choices.setMoodFollows(follows)
        case .setKeepHistory, .askToClearHistory, .cancelClearHistory, .clearHistory: changeHistory(command)
        case .readProcesses, .showInProcesses, .showPorts: openProcesses(command)
        default: move(command)
        }
    }

    /// What the window shows now.
    public func content() -> ScreenContent {
        let follows = choices.current.moodFollowsMac
        let processor = resourcePage(.processor)
        let memory = resourcePage(.memory)
        let processes = processesPage
        let startup = startupPage
        let battery = batteryPage
        let network = networkPage
        let treat = TreatContent(
            run: lastRun, list: ignored, chosen: navigation.chosen, moodFollows: follows, keeper: treatment)
        return ScreenContent(
            page: navigation.page, phase: phase,
            subtitle: subtitle(pages: [
                .processor: processor.subtitle, .memory: memory.subtitle, .processes: processes.subtitle,
                .startup: startup.subtitle, .battery: battery.subtitle, .network: network.subtitle,
                .treat: treat.subtitle,
            ]),
            chip: machine?.chip,
            notices: notices + [choices.notice].compactMap { $0 }, showsCheckList: navigation.showsCheckList,
            treat: treat,
            ignored: IgnoredContent(list: ignored, moodFollows: follows), recordTab: navigation.recordTab,
            settingsTab: navigation.settingsTab,
            general: GeneralContent(
                moodFollowsMac: follows, keepHistory: choices.current.keepHistory,
                message: choices.message ?? choices.notice),
            report: lastRun?.report(
                machine: machine, list: ignored, app: background?.appCost,
                sleepHolds: background?.collected.sleepFindings.count ?? 0),
            processor: processor, memory: memory, processes: processes, startup: startup, battery: battery,
            network: network, history: historyContent,
            background: background?.windowContent() ?? .off, projectFolders: projectFoldersContent)
    }

    /// Returns when no checkup is running.
    public func waitForCheck() async {
        await run?.value
    }

    private func reloadSettings() {
        let loaded = loadSettings(
            LastWorking(
                diskSpace: settings.diskSpace, processor: settings.processor, processes: settings.processes,
                memory: settings.memory, battery: settings.battery, network: settings.network,
                history: settings.history, background: settings.background))
        settings = loaded.settings
        notices = loaded.problems.map(\.notice)
    }

    private func loadSavedOnce() {
        guard !askedForSaved else { return }
        askedForSaved = true
        ignored.load()
        choices.load()
    }

    private func start() {
        if case .checking = stage { return }
        treatment.checkupStarted()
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
        await feedNetworkLedger()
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
        // A completed checkup is saved, and what the saved checkups show is added to the results.
        let saved = await history.record(results, limits: settings.history, keep: choices.current.keepHistory)
        guard !Task.isCancelled, number == runNumber else { return }
        show(CheckupRun(results: saved, checks: checks, disabled: disabled, checkedAt: now()))
        // After showing, so a Stop can no longer discard a run the list was already changed for.
        ignored.reconcile(saved)
    }

    private func show(_ finished: CheckupRun) {
        lastRun = finished
        treatment.newCheckup()
        navigation.picked = nil
        stage = .home
        ignored.dismissMessage()
    }

    private func move(_ command: Command) {
        // A message about one page's action would be out of place on the next.
        if case .select(let page) = command {
            ignored.dismissMessage()
            choices.dismissMessage()
            history.ask(false)
            changeProcessesPage(to: page)
            changeStartupPage(to: page)
            changeBatteryPage(to: page)
            changeNetworkPage(to: page)
        } else if handleStartup(command) || handleBattery(command) || handleNetwork(command) || handleTreat(command)
            || changeProjectFolders(command)
        {
            return
        }
        navigation.apply(command)
    }

    private func advance(run number: Int, of total: Int) {
        guard number == runNumber, case .checking = stage else { return }
        ended += 1
        stage = .checking(progress: Double(ended) / Double(total))
    }
}
