import Foundation
import MacStethoCore
import MacStethoEngine
import MacStethoSettings
import Observation

/// The state behind the window: what is on screen and the checkup that is running.
@MainActor @Observable
public final class ScanModel {
    private var page = Page.scan
    private var phase = Phase.welcome
    private var showsCheckList = false
    private var notices: [String] = []
    private var machine: Machine?
    private var home: HomeContent?
    /// When the checks on the home screen ran, or nil if none did.
    private var checkedAt: Date?

    @ObservationIgnored private var settings = AppSettings.default
    @ObservationIgnored private var run: Task<Void, Never>?
    /// Goes up on each start and stop, so late news from an older run is dropped.
    @ObservationIgnored private var runNumber = 0
    @ObservationIgnored private var ended = 0

    private let engine = CheckupEngine(checks: [])
    private let loadSettings: @Sendable (DiskSpaceLimits) -> LoadedSettings
    private let makeChecks: @Sendable (AppSettings) -> [any Check]
    private let reader: any MachineReading
    private let hold: Duration
    private let now: @Sendable () -> Date

    /// A model that reads settings, builds checks and reads the machine through what it is given.
    public init(
        settings: @escaping @Sendable (DiskSpaceLimits) -> LoadedSettings,
        checks: @escaping @Sendable (AppSettings) -> [any Check],
        machine: any MachineReading,
        minimumCheckingTime: Duration = .seconds(1),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        loadSettings = settings
        makeChecks = checks
        reader = machine
        hold = minimumCheckingTime
        self.now = now
    }

    /// Reads the settings and the machine, at launch.
    public func open() async {
        reloadSettings()
        machine = try? await reader.machine()
    }

    /// Does what the user asked. Opening the permission settings is left to the app.
    public func send(_ command: Command) {
        switch command {
        case .select(let chosen): page = chosen
        case .start: start()
        case .stop: stop()
        case .showCheckList: showsCheckList = true
        case .hideCheckList: showsCheckList = false
        case .allowAccess: break
        }
    }

    /// What the window shows now.
    public func content() -> ScreenContent {
        ScreenContent(
            page: page, phase: phase, subtitle: subtitle, chip: machine?.chip,
            notices: notices, showsCheckList: showsCheckList)
    }

    /// Returns when no checkup is running.
    public func waitForCheck() async {
        await run?.value
    }

    private var subtitle: String {
        guard page == .scan else { return "" }
        switch phase {
        case .welcome: return "Nothing has been checked yet."
        case .checking: return "You can keep working."
        case .home:
            let age = checkedAt.map { Format.checkedAgo(seconds: now().timeIntervalSince($0)) }
            return [machine.map(Format.machine), age].compactMap { $0 }.joined(separator: " ")
        }
    }

    private func reloadSettings() {
        let loaded = loadSettings(settings.diskSpace)
        settings = loaded.settings
        notices = loaded.problems.map(\.notice)
    }

    private func start() {
        if case .checking = phase { return }
        reloadSettings()
        showsCheckList = false
        let checks = makeChecks(settings)
        let disabled = settings.disabledChecks
        let total = checks.count { !disabled.contains($0.id) }
        // With nothing to check, the checking screen would claim a check that never happens.
        guard total > 0 else {
            showHome(CheckupResults(results: []), disabled: disabled, checkedAt: nil)
            return
        }
        runNumber += 1
        ended = 0
        phase = .checking(progress: 0)
        let number = runNumber
        let previous = run
        run = Task {
            // A stopped run ends at once; the engine takes one run at a time.
            await previous?.value
            await checkUp(checks, disabled: disabled, number: number)
        }
    }

    private func stop() {
        guard case .checking = phase else { return }
        runNumber += 1
        run?.cancel()
        phase = home.map(Phase.home) ?? .welcome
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
        guard !Task.isCancelled, number == runNumber else { return }
        guard let results else {
            phase = home.map(Phase.home) ?? .welcome
            return
        }
        showHome(results, disabled: disabled, checkedAt: now())
    }

    private func showHome(_ results: CheckupResults, disabled: Set<String>, checkedAt date: Date?) {
        let content = HomeContent(results: results, diskDisabled: disabled.contains("diskSpace"))
        home = content
        checkedAt = date
        phase = .home(content)
    }

    private func advance(run number: Int, of total: Int) {
        guard number == runNumber, case .checking = phase else { return }
        ended += 1
        phase = .checking(progress: Double(ended) / Double(total))
    }
}
