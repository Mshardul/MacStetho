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
    /// What the Network page shows.
    public let network: NetworkPageContent
    /// What the Record page's History tab shows.
    public let history: HistoryContent
    /// What Settings and the one-time dialogs show about checking in the background.
    public let background: BackgroundContent
    /// What Settings > Folders shows about the project folders.
    public let projectFolders: ProjectFoldersContent

    /// The window's content from its parts.
    public init(
        page: Page, phase: Phase, subtitle: String, chip: String?, notices: [String], showsCheckList: Bool,
        treat: TreatContent = TreatContent(empty: .notChecked), ignored: IgnoredContent = IgnoredContent(),
        recordTab: RecordTab = .report, settingsTab: SettingsTab = .ignored,
        general: GeneralContent = GeneralContent(), report: String? = nil,
        processor: ResourcePageContent = .notChecked(.processor),
        memory: ResourcePageContent = .notChecked(.memory), processes: ProcessesPageContent = .notRead,
        startup: StartupPageContent = .notRead, battery: BatteryPageContent = .empty,
        network: NetworkPageContent = .empty, history: HistoryContent = .nothingSaved,
        background: BackgroundContent = .off, projectFolders: ProjectFoldersContent = ProjectFoldersContent()
    ) {
        self.projectFolders = projectFolders
        self.processes = processes
        self.startup = startup
        self.battery = battery
        self.network = network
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
        case .treat: treat.title
        case .processor: processor.title
        case .memory: memory.title
        case .processes: processes.title
        case .startup: startup.title
        case .battery: battery.title
        case .network: network.title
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
