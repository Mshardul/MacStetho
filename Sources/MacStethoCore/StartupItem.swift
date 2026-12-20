import Foundation

/// Which folder a startup item was found in, and so who it starts for.
public enum StartupSource: Equatable, Sendable {
    /// The user's own launch agents. The only ones the app may switch.
    case user
    /// Launch agents for every user.
    case allUsers
    /// Launch daemons, which start with the Mac.
    case system
}

/// One thing that starts on its own. Only the label, the executable's name and the owning app's name are kept
/// from the launch file; never a path, an argument or an environment value.
public struct StartupItem: Equatable, Sendable {
    /// The label the launch file gives it. The only value ever passed to the switch.
    public let id: String
    /// What the list shows: the executable's name, else the label.
    public let name: String
    /// The app whose bundle holds the executable.
    public let owner: OwnerApp
    /// Where it was found.
    public let source: StartupSource
    /// Whether it will start next time. False when it is disabled.
    public let isOn: Bool
    /// Whether the executable it names is on this Mac, or nil when that could not be told.
    public let programExists: Bool?
    /// The executable's file name, for matching a running process. Never a path.
    public let executableName: String?

    /// One startup item.
    public init(
        id: String, name: String, owner: OwnerApp, source: StartupSource, isOn: Bool, programExists: Bool?,
        executableName: String?
    ) {
        self.id = id
        self.name = name
        self.owner = owner
        self.source = source
        self.isOn = isOn
        self.programExists = programExists
        self.executableName = executableName
    }
}

/// Everything found in the launch folders in one reading.
public struct StartupSnapshot: Equatable, Sendable {
    /// What starts on its own.
    public let items: [StartupItem]
    /// How many files could not be read. Only a count, never a name.
    public let unreadable: Int
    /// When the reading ended.
    public let takenAt: Date

    /// The items found, how many files could not be read, and when.
    public init(items: [StartupItem], unreadable: Int, takenAt: Date) {
        self.items = items
        self.unreadable = unreadable
        self.takenAt = takenAt
    }
}

/// Reads what starts on its own.
public protocol StartupReading: Sendable {
    /// The items in the three launch folders. Throws `ReadError`.
    func items() async throws -> StartupSnapshot
}

/// Switches a startup item on or off. It stops nothing that is running.
public protocol StartupSwitching: Sendable {
    /// Disables or enables the item with this label. Throws `ReadError`.
    func setOn(_ isOn: Bool, itemID: String) async throws
}

/// A reader that always fails, for a collector given no startup list.
public struct NoStartupList: StartupReading {
    /// A reader that always fails.
    public init() {}

    /// Always throws `ReadError.unavailable`.
    public func items() async throws -> StartupSnapshot {
        throw ReadError.unavailable
    }
}
