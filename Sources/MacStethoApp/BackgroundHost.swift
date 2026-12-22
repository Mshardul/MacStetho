import AppKit
import BatteryCheck
import DeveloperLeftoversCheck
import DiskSpaceCheck
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoScreens
import MacStethoSettings
import MacStethoSystem
import MacStethoTreatment
import MemoryCheck
import Observation
import ProcessorCheck
import ServiceManagement

/// The one place where the background collector meets the real Mac: it builds the collector from the real parts,
/// runs its timer, follows sleep and wake, and hands notification clicks to the screens. Checked by hand, never
/// by tests.
@MainActor @Observable
final class BackgroundHost {
    static let shared = BackgroundHost()

    /// The window's model.
    let scan: ScanModel
    /// The menu bar item's model. Nil until the settings have been read.
    private(set) var background: BackgroundModel?
    /// Opens the window. Set by the menu bar item, which is where the scene's `openWindow` is available.
    @ObservationIgnored var openWindow: (() -> Void)?

    @ObservationIgnored private let store: EncryptedHistoryFile
    @ObservationIgnored private let network: NetworkWiring
    @ObservationIgnored private let notifications = NotificationDelivery()
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var sleeper: Task<Void, Never>?
    @ObservationIgnored private var wakeWaiter: CheckedContinuation<Void, Never>?
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var isAsleep = false

    private init() {
        let store = EncryptedHistoryFile(folder: EncryptedHistoryFile.defaultFolder, key: KeychainKey())
        self.store = store
        let preferences = PreferenceStore(file: PreferenceStore.defaultFile)
        let activity = EncryptedActivityLog(folder: EncryptedActivityLog.defaultFolder, key: KeychainKey.activity)
        let network = NetworkWiring()
        self.network = network
        scan = ScanModel(
            settings: { SettingsLoader(file: SettingsLoader.defaultFile).load(lastWorking: $0) },
            checks: {
                [
                    DiskSpaceCheck(reader: SystemDiskSpaceReader(), limits: $0.diskSpace),
                    ProcessorCheck(reader: SystemProcessSampler(), limits: $0.processor),
                    MemoryCheck(reader: SystemMemoryReader(), limits: $0.memory),
                    BatteryCheck(
                        health: SystemBatteryHealthReader(), limit: SystemChargeLimitReader(), limits: $0.battery),
                    DeveloperLeftoversCheck(
                        caches: SystemCacheReader(), builds: SystemBuildFolderFinder(),
                        folders: { await Self.projectFolders(saved: preferences) }),
                    network.check(limits: $0.network),
                ]
            },
            machine: SystemMachineReader(),
            ignored: IgnoreStore(file: IgnoreStore.defaultFile),
            preferences: preferences,
            history: store, inventory: network.inventory, startupReader: SystemStartupReader(),
            startupSwitcher: SystemStartupSwitcher(), energy: SystemEnergyRankingReader(),
            sleep: SystemSleepHoldingReader(), bluetooth: SystemBluetoothBatteryReader(),
            interfaces: network.interfaces, apps: network.apps, connections: network.connections,
            ledger: network.ledger, ledgerFile: network.file,
            treater: Treater(remover: SystemRemover(), log: activity, now: { Date() }), activity: activity)
    }

    /// The project folders as saved when the check runs, or the guess when nothing readable is saved, turned
    /// into places strictly inside the home folder. Read at check time, so a change in Settings is followed.
    private nonisolated static func projectFolders(saved: PreferenceStore) async -> [URL] {
        let names = (try? await saved.load())?.projectFoldersInUse ?? Preferences.guessedProjectFolders
        return ProjectFolderNames.resolve(names, home: FileManager.default.homeDirectoryForCurrentUser)
    }

    /// Reads the settings and what the user chose, builds the collector and starts its timer.
    func start() async {
        guard background == nil else { return }
        await scan.open()
        let model = makeBackground(settings: scan.loadedSettings)
        background = model
        await model.start()
        // The window may have opened before the model existed to be told.
        if NSApp.windows.contains(where: { $0.styleMask.contains(.titled) && $0.isVisible }) { model.windowOpened() }
        // Launched with no window, nothing needs the history points the window would have read.
        if !model.windowOpen { scan.releaseWindowCaches() }
        notifications.onOpen { [weak self] id in Task { @MainActor in self?.open(problem: id) } }
        observeSleepAndWake()
        observeQuit()
        runLoop()
    }

    private func makeBackground(settings: AppSettings) -> BackgroundModel {
        let rules = AlertRules()
        let latest = LatestDisk()
        let judge = ProblemJudge(
            limits: settings.background,
            diskLevel: { settings.diskSpace.level(freeBytes: $0.freeBytes, totalBytes: $0.totalBytes) },
            stuck: { ProcessorCheck(reader: SystemProcessSampler(), limits: settings.processor).stuckProcesses(in: $0) }
        )
        let scan = scan
        let collector = Collector(
            sampler: RememberingSampler(base: SystemLightSampler(), latest: latest), processes: SystemProcessSampler(),
            store: store,
            deliverer: AppAlertDelivery(
                notifications: notifications, latest: latest, moodFollows: { scan.moodFollowsMac }),
            ownCost: SystemOwnCost(), judge: judge, settings: settings, muted: { rules.muted() },
            enabled: { rules.enabled() }, startup: SystemStartupReader(),
            seen: StartupSeenStore(file: StartupSeenStore.defaultFile), sleep: SystemSleepHoldingReader(),
            network: network.collectorParts(limits: settings.network))
        return BackgroundModel(
            scan: scan, collector: collector, rules: rules, login: AppLogin(),
            permissions: AppPermission(notifications: notifications))
    }

    // MARK: - Timer

    private func runLoop() {
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if isAsleep {
                    await waitForWake()
                    continue
                }
                guard let interval = await tick() else { continue }
                let nap = Task<Void, Never> { try? await Task.sleep(for: interval, tolerance: interval / 10) }
                sleeper = nap
                await nap.value
            }
        }
    }

    private func tick() async -> Duration? {
        let power = PowerReader().current()
        let context = CollectorContext(
            onBattery: power.onBattery, lowPowerMode: power.lowPowerMode, thermalPressure: power.thermalPressure,
            asleep: isAsleep)
        return await background?.tick(context)
    }

    private func waitForWake() async {
        await withCheckedContinuation { wakeWaiter = $0 }
    }

    // MARK: - Sleep and wake

    private func observeSleepAndWake() {
        let center = NSWorkspace.shared.notificationCenter
        observe(center, NSWorkspace.willSleepNotification) { await $0.fallAsleep(saving: true) }
        observe(center, NSWorkspace.screensDidSleepNotification) { await $0.fallAsleep(saving: false) }
        observe(center, NSWorkspace.didWakeNotification) { $0.wakeUp() }
        observe(center, NSWorkspace.screensDidWakeNotification) { $0.wakeUp() }
    }

    /// Saves today's network ledger as the app quits, so a quit loses nothing. The write is quick and done in place.
    private func observeQuit() {
        let network = network
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: nil
        ) { _ in network.saveNow() }
    }

    private func observe(
        _ center: NotificationCenter, _ name: Notification.Name,
        _ react: @escaping @MainActor (BackgroundHost) async -> Void
    ) {
        observers.append(
            Task { [weak self] in
                for await _ in center.notifications(named: name) {
                    guard let self else { return }
                    await react(self)
                }
            })
    }

    private func fallAsleep(saving: Bool) async {
        isAsleep = true
        if saving { await background?.flush() }
    }

    private func wakeUp() {
        isAsleep = false
        sleeper?.cancel()
        wakeWaiter?.resume()
        wakeWaiter = nil
    }

    // MARK: - Window and panel

    /// Brings the window forward, as the panel and a notification ask.
    func showWindow() {
        NSApp.setActivationPolicy(.regular)
        openWindow?()
        NSApp.activate()
    }

    private func open(problem id: String) {
        showWindow()
        background?.send(.openProblem(id))
    }

    /// What the panel asks for. Opening a page brings the window forward; the rest goes to the screens.
    func panelSend(_ command: Command) {
        switch command {
        case .select:
            showWindow()
            scan.send(command)
        case .quitApp:
            NSApp.terminate(nil)
        default:
            scan.send(command)
        }
    }

    /// Does here what only the real Mac can, and passes the rest to the screens.
    func windowSend(_ command: Command) {
        switch command {
        case .quitApp:
            NSApp.terminate(nil)
        case .openLoginSettings:
            SMAppService.openSystemSettingsLoginItems()
        case .openNotificationSettings:
            openSettingsPane("x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        default:
            scan.send(command)
        }
    }

    private func openSettingsPane(_ address: String) {
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}
