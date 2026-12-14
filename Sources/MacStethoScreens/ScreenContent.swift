/// A page of the side rail.
public enum Page: String, CaseIterable, Sendable {
    case scan, treat, processor, memory, disk, battery, network, apps, startup, record, settings, about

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

/// What the user asked for.
public enum Command: Equatable, Sendable {
    case select(Page)
    case start, stop, showCheckList, hideCheckList, allowAccess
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

    /// The window's content from its parts.
    public init(
        page: Page, phase: Phase, subtitle: String, chip: String?, notices: [String], showsCheckList: Bool
    ) {
        self.page = page
        self.phase = phase
        self.subtitle = subtitle
        self.chip = chip
        self.notices = notices
        self.showsCheckList = showsCheckList
    }

    /// The window's title.
    public var title: String {
        guard page == .scan else { return page.name }
        return switch phase {
        case .welcome: "Welcome"
        case .checking: "Checking your Mac"
        case .home(let home): home.title
        }
    }
}
