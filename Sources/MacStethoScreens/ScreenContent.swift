import Foundation
import MacStethoCollector

/// A page of the side rail.
public enum Page: String, CaseIterable, Sendable {
    case scan, treat, processor, memory, processes, disk, battery, network, apps, startup, record, settings, about

    /// The name under its icon.
    public var name: String {
        self == .settings ? "Settings" : rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }
}

/// Where the Scan page is.
public enum Phase: Equatable, Sendable {
    /// Nothing has been checked.
    case welcome
    /// A checkup is running, this far through from 0 to 1.
    case checking(progress: Double)
    /// The results of the last checkup.
    case home(HomeContent)
}

/// Which battery graph is shown.
public enum BatteryGraph: Equatable, Sendable {
    case capacity, today
}

/// A tab of the Record page.
public enum RecordTab: String, CaseIterable, Sendable {
    case history = "History"
    case report = "Health report"
}

/// A tab of the Settings page.
public enum SettingsTab: String, CaseIterable, Sendable {
    case general = "General"
    case checks = "Checks"
    case alerts = "Alerts"
    case folders = "Folders"
    case ignored = "Ignored"
    case privacy = "Privacy and updates"
}

/// What the user asked for.
public enum Command: Equatable, Sendable {
    case select(Page)
    case start, stop, showCheckList, hideCheckList, allowAccess
    case choose(String)
    /// Shows the panel for a process on the Processor or Memory page. `nil` closes it, but the window never
    /// sends it: picking the same row again keeps the panel, and leaving the page or a new checkup closes it.
    case pick(String?)
    case ignore(String)
    case stopIgnoring(String)
    case retryList, startNewList, showListFile, seeIgnored
    case recordTab(RecordTab)
    case settingsTab(SettingsTab)
    case setMoodFollows(Bool)
    /// Turns saving each checkup to the history on or off. What is already saved stays.
    case setKeepHistory(Bool)
    /// Asks "Clear history?" first. Nothing is deleted until `clearHistory`.
    case askToClearHistory, cancelClearHistory
    /// Deletes every saved checkup and set-aside history file.
    case clearHistory
    case copyReport, saveReport
    /// A switch of the first-run dialog, before Continue is pressed.
    case setOnboardingChoice(OnboardingSwitch, Bool)
    /// Applies the first-run switches, or applies none of them.
    case finishOnboarding, skipOnboarding
    /// Turns checking in the background on or off.
    case setMonitoring(Bool)
    /// Turns starting at login on or off.
    case setOpenAtLogin(Bool)
    /// Makes the menu bar icon grey, or coloured again.
    case setGreyIcon(Bool)
    /// Turns one kind of alert on or off.
    case setAlertType(Problem.Kind, Bool)
    /// Mutes one problem until tomorrow, takes that back right after, or ends it later in Settings.
    case muteToday(String)
    case undoMute(String)
    case unmute(String)
    /// The answers to the questions asked as the window closes and at the first serious problem.
    case answerLoginAtClose(Bool)
    case dismissCloseNotice
    case answerAlertsAsk(Bool)
    /// Opens the page of the problem a notification was about.
    case openProblem(String)
    /// What needs the Mac itself, so the app does it: open a pane of System Settings, or quit.
    case openLoginSettings, openNotificationSettings, quitApp
    /// Reads the process list again. The Processes page also reads when it is opened.
    case readProcesses
    /// Reads the startup list again. The Startup page also reads when it is opened.
    case readStartup
    /// Reads the Battery page's live lists again.
    case readBattery
    /// Picks an energy row, or closes the panel with `nil`.
    case batteryPick(String?)
    /// Which battery graph is shown.
    case batteryGraph(BatteryGraph)
    /// Shows the panel for a startup item by its label, or closes it with `nil`.
    case startupPick(String?)
    /// Flips a startup item. Switching off from the list asks first, unless its panel was already shown.
    case startupFlip(id: String, isOn: Bool)
    /// Answers the question about switching off: yes, or keep it on.
    case confirmSwitchOff, cancelSwitchOff
    /// The list shown on the Processes page. The pick stays.
    case processesView(ProcessesView)
    /// What was typed in the Processes search box.
    case processesSearch(String)
    /// What the Processes lists are sorted by.
    case processesSort(ProcessesSort)
    /// Shows the panel for a process by its key, or closes it with `nil`.
    case processesPick(String?)
    /// Opens or closes a group of the By app list.
    case toggleProcessGroup(String)
    /// Opens Processes, in the All list, on one process by name and start time.
    case showInProcesses(name: String, startedAt: Date?)
    /// Opens Processes on its Ports list.
    case showPorts

    /// Whether the background model, not the window's model, handles this command.
    var isBackground: Bool {
        switch self {
        case .setOnboardingChoice, .finishOnboarding, .skipOnboarding, .setMonitoring, .setOpenAtLogin,
            .setAlertType, .muteToday, .undoMute, .unmute, .answerLoginAtClose, .dismissCloseNotice,
            .answerAlertsAsk, .openProblem, .setGreyIcon:
            true
        default:
            false
        }
    }
}

/// Where the user is in the app.
struct Navigation {
    var page = Page.scan
    var showsCheckList = false
    var recordTab = RecordTab.report
    var settingsTab = SettingsTab.general
    /// The finding chosen on the Treat page.
    var chosen: String?
    /// The process picked on the Processor or Memory page.
    var picked: String?
    /// Where the user is on the Processes page.
    var processes = ProcessesNavigation()

    /// Moves as a command says. Commands that do not move are left alone.
    mutating func apply(_ command: Command) {
        switch command {
        case .select(let target):
            page = target
            picked = nil
            processes.picked = nil
        case .showCheckList, .hideCheckList: showsCheckList = command == .showCheckList
        case .choose(let id): chosen = id
        case .pick(let id): picked = id
        case .recordTab(let tab): recordTab = tab
        case .settingsTab(let tab): settingsTab = tab
        case .seeIgnored: (page, settingsTab) = (.settings, .ignored)
        default: applyToProcesses(command)
        }
    }

    /// The commands of the Processes page, and the two that open it from another page.
    private mutating func applyToProcesses(_ command: Command) {
        switch command {
        case .processesView(let view): processes.view = view
        case .processesSearch(let query): processes.query = query
        case .processesSort(let sort): processes.sort = sort
        case .processesPick(let key): processes.picked = key
        case .toggleProcessGroup(let id): toggleGroup(id)
        case .showInProcesses: open(.all)
        case .showPorts: open(.ports)
        default: break
        }
    }

    private mutating func open(_ view: ProcessesView) {
        (page, picked, processes.view, processes.picked) = (.processes, nil, view, nil)
    }

    private mutating func toggleGroup(_ id: String) {
        if !processes.openGroups.insert(id).inserted { processes.openGroups.remove(id) }
    }
}

/// Everything the window shows, as plain values.
public struct ScreenContent: Equatable, Sendable {
    /// The page chosen in the rail.
    public let page: Page
    /// Where the Scan page is.
    public let phase: Phase
    /// The line under the title.
    public let subtitle: String
    /// The chip's name, if it could be read.
    public let chip: String?
    /// Problems to tell the user about.
    public let notices: [String]
    /// Whether the list of what gets checked is open.
    public let showsCheckList: Bool

    /// What the Treat page shows.
    public let treat: TreatContent
    /// What Settings > Ignored shows.
    public let ignored: IgnoredContent
    /// The tab chosen on the Record page.
    public let recordTab: RecordTab
    /// The tab chosen on the Settings page.
    public let settingsTab: SettingsTab
    /// What Settings > General shows.
    public let general: GeneralContent
    /// The shareable report, or nil before the first checkup.
    public let report: String?
    /// What the Processor page shows.
    public let processor: ResourcePageContent
    /// What the Memory page shows.
    public let memory: ResourcePageContent
    /// What the Processes page shows.
    public let processes: ProcessesPageContent
    /// What the Startup page shows.
    public let startup: StartupPageContent
    /// What the Battery page shows.
    public let battery: BatteryPageContent
    /// What the Record page's History tab shows.
    public let history: HistoryContent
    /// What Settings and the one-time dialogs show about checking in the background.
    public let background: BackgroundContent

    /// The window's content from its parts.
    public init(
        page: Page, phase: Phase, subtitle: String, chip: String?, notices: [String], showsCheckList: Bool,
        treat: TreatContent = TreatContent(empty: .notChecked), ignored: IgnoredContent = IgnoredContent(),
        recordTab: RecordTab = .report, settingsTab: SettingsTab = .ignored,
        general: GeneralContent = GeneralContent(), report: String? = nil,
        processor: ResourcePageContent = .notChecked(.processor),
        memory: ResourcePageContent = .notChecked(.memory), processes: ProcessesPageContent = .notRead,
        startup: StartupPageContent = .notRead, battery: BatteryPageContent = .empty,
        history: HistoryContent = .nothingSaved,
        background: BackgroundContent = .off
    ) {
        self.processes = processes
        self.startup = startup
        self.battery = battery
        self.background = background
        self.history = history
        self.processor = processor
        self.memory = memory
        self.page = page
        self.phase = phase
        self.subtitle = subtitle
        self.chip = chip
        self.notices = notices
        self.showsCheckList = showsCheckList
        self.treat = treat
        self.ignored = ignored
        self.recordTab = recordTab
        self.settingsTab = settingsTab
        self.general = general
        self.report = report
    }

    /// The window's title.
    public var title: String {
        switch page {
        case .scan: scanTitle
        case .treat: "Prescription"
        case .processor: processor.title
        case .memory: memory.title
        case .processes: processes.title
        case .startup: startup.title
        case .battery: battery.title
        case .record: recordTab == .report ? "Health report to share" : "Medical record"
        default: page.name
        }
    }

    private var scanTitle: String {
        switch phase {
        case .welcome: "Welcome"
        case .checking: "Checking your Mac"
        case .home(let home): home.title
        }
    }
}
