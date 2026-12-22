import Foundation
import MacStethoCollector
import MacStethoSettings
import Observation

/// What the app costs the Mac, for the shareable report. It describes MacStetho only.
public struct AppCost: Equatable, Sendable {
    /// Memory the app holds.
    public let memoryBytes: Int64?
    /// Its average processor use over the last hour, in percent of one core.
    public let processorPercent: Double?
}

/// The state behind the menu bar item: what the collector found, what the user chose, and the questions asked.
/// The commands and the saved choices are in `BackgroundModel+Choices.swift`.
@MainActor @Observable
public final class BackgroundModel {
    /// What the collector knows after its last tick.
    public private(set) var collected = CollectorState()
    /// Whether the window should close now, because its one-time question was answered.
    public internal(set) var closeWindowNow = false
    /// Whether the panel is open.
    public var panelOpen = false
    /// Whether the window is open.
    public private(set) var windowOpen = false
    /// Whether the window shows a page with a list of processes.
    public var windowOnProcessPage = false

    var login: LoginState
    var permission = AlertPermission.notAsked
    var closeDialog: CloseDialog?
    var asksAboutAlerts = false
    var draft: [OnboardingSwitch: Bool] = [.monitoring: true, .login: true, .alerts: true]
    @ObservationIgnored private var base = CollectorContext()
    @ObservationIgnored private var isLoaded = false
    @ObservationIgnored var pending: [Task<Void, Never>] = []

    weak var scan: ScanModel?
    private let collector: Collector
    let rules: AlertRules
    let loginControl: any LoginControlling
    let permissions: any AlertPermissionControlling
    let now: @Sendable () -> Date

    /// A model for this window's model and collector, with the real or made-up login item and permission.
    public init(
        scan: ScanModel, collector: Collector, rules: AlertRules, login: any LoginControlling,
        permissions: any AlertPermissionControlling, now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.scan = scan
        self.collector = collector
        self.rules = rules
        loginControl = login
        self.login = login.state
        self.permissions = permissions
        self.now = now
        scan.attach(self)
    }

    /// Reads what the user chose, the login item and the permission. Call it once at launch.
    public func start() async {
        await scan?.loadSaved()
        permission = await permissions.current()
        login = loginControl.state
        isLoaded = true
        syncRules()
    }

    /// Returns when nothing is waiting to be saved or asked.
    public func wait() async {
        await scan?.waitForChoices()
        for task in pending { await task.value }
        pending = []
    }

    /// One step of the timer. Returns how long to wait, or nil while the Mac sleeps. With monitoring off and
    /// nothing open there is nothing to read, so it waits the slow interval.
    public func tick(_ system: CollectorContext) async -> Duration? {
        let monitoring = background.monitoring
        login = loginControl.state
        guard monitoring || panelOpen || windowOpen else {
            return system.asleep ? nil : .seconds(slowSeconds)
        }
        var context = system
        context.panelOpen = panelOpen
        context.windowOnProcessPage = windowOnProcessPage
        context.recording = monitoring
        base = context
        collected = await collector.tick(at: now(), context: context)
        if !collected.problems.isEmpty || collected.newStartupAlerted, permission == .notAsked,
            !background.askedAlertsAtProblem
        {
            asksAboutAlerts = true
        }
        return collected.nextInterval
    }

    /// The panel under the menu bar icon.
    public func panel() -> MenuPanelContent {
        var progress: Double?
        if let stage = scan?.stage, case .checking(let done) = stage { progress = done }
        return MenuPanelContent(
            PanelFacts(
                light: collected.lastLight, problems: collected.problems, now: now(),
                checkedAt: scan?.lastRun?.checkedAt, diskLimits: scan?.settings.diskSpace ?? .default,
                choices: background, login: login, permission: permission, context: base, windowOpen: windowOpen,
                progress: progress, moodFollows: scan?.choices.current.moodFollowsMac ?? true,
                sleepHold: !collected.sleepFindings.isEmpty,
                batteryWorn: scan?.lastRun?.findings.contains { $0.id == "battery.worn" } ?? false,
                batteryFailed: scan?.lastRun?.findings.contains { $0.id == "battery.failure" } ?? false,
                leftoverNetwork: leftoverNetwork, networkFailed: networkFailed))
    }

    private var leftoverNetwork: Bool {
        if !collected.leftoverFindings.isEmpty { return true }
        return scan?.lastRun?.findings.contains { $0.id.hasPrefix("network.leftover.") } ?? false
    }

    private var networkFailed: Bool {
        if case .couldNotCheck = scan?.lastRun?.result(for: "network")?.outcome { return true }
        return false
    }

    /// What the window shows about the background.
    func windowContent() -> BackgroundContent {
        let choices = background
        return BackgroundContent(
            monitoring: choices.monitoring, login: login, permission: permission,
            alertRows: Self.alertRows(choices), muted: mutedRows(choices),
            onboarding: isLoaded && !choices.onboarded ? OnboardingContent(draft: draft) : nil,
            closeDialog: closeDialog, asksAboutAlerts: asksAboutAlerts, muteOffer: muteOffer(choices),
            greyIcon: choices.greyIcon)
    }

    /// Whether the menu bar icon is grey.
    public var iconIsGrey: Bool { background.greyIcon }

    /// Writes the buffered history points to disk. The app calls it at sleep and before quitting.
    public func flush() async {
        await collector.flushHistory(at: now())
    }

    /// The choice to mute the stuck process picked on the Processor page, if it is a problem now.
    private func muteOffer(_ choices: BackgroundChoices) -> BackgroundContent.MuteOffer? {
        guard let scan, scan.navigation.page == .processor, let detail = scan.resourcePage(.processor).detail,
            let problem = collected.problems.first(where: { $0.kind == .stuckApp && $0.subject == detail.title })
        else { return nil }
        let until = choices.mutedUntil[problem.id] ?? .distantPast
        return BackgroundContent.MuteOffer(id: problem.id, name: detail.title, isMuted: until > now())
    }

    /// What the app costs, for the shareable report.
    var appCost: AppCost? {
        collected.ownMemoryBytes == nil
            ? nil
            : AppCost(memoryBytes: collected.ownMemoryBytes, processorPercent: collected.ownProcessorPercentLastHour)
    }

    /// The window opened.
    public func windowOpened() {
        windowOpen = true
        closeWindowNow = false
    }

    /// The user asked to close the window. Returns whether it may close now. The first time, a dialog comes
    /// first, so closing never surprises the user.
    public func requestClose() -> Bool {
        if background.closeNoticeShown || !isLoaded { return true }
        closeDialog = login == .off ? .askLogin : .staysInMenuBar
        return false
    }

    /// The window closed. What only the window needs is let go.
    public func windowClosed() {
        windowOpen = false
        closeWindowNow = false
        scan?.releaseWindowCaches()
    }
}
