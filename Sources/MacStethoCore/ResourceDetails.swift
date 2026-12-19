import Foundation

/// One line of a Processor or Memory page. It may hold names read from the Mac, so it is
/// shown on screen only and never saved or reported. The history copies a few busy lines into
/// its own private, encrypted store (see the history design); the list itself is never saved.
public struct ResourceRow: Equatable, Sendable {
    /// Identity of the row within its list.
    public let id: String
    /// The executable's name.
    public let name: String
    /// The app it belongs to, if any.
    public let ownerName: String?
    /// Whether that app is open, if known.
    public let ownerIsRunning: Bool?
    /// Whether it is part of macOS.
    public let isSystem: Bool
    /// Processor use now, as a percent of one core.
    public let percent: Double?
    /// Processor use averaged since it started, as a percent of one core.
    public let averagePercentSinceStart: Double?
    /// Memory it holds.
    public let bytes: Int64?
    /// How long it has been running.
    public let runningSeconds: Double
    /// A port it listens on.
    public let port: Int?
    /// The finding that mentions it, if any.
    public let findingID: String?
    /// When the process started, if known. With its name it identifies the process across checkups.
    public let startedAt: Date?

    /// One line of a resource page.
    public init(
        id: String, name: String, ownerName: String?, ownerIsRunning: Bool?, isSystem: Bool,
        percent: Double?, averagePercentSinceStart: Double?, bytes: Int64?, runningSeconds: Double,
        port: Int?, findingID: String?, startedAt: Date? = nil
    ) {
        self.startedAt = startedAt
        self.id = id
        self.name = name
        self.ownerName = ownerName
        self.ownerIsRunning = ownerIsRunning
        self.isSystem = isSystem
        self.percent = percent
        self.averagePercentSinceStart = averagePercentSinceStart
        self.bytes = bytes
        self.runningSeconds = runningSeconds
        self.port = port
        self.findingID = findingID
    }
}

/// The list a resource page is built from. Never saved with the result.
public struct ResourceDetails: Equatable, Sendable {
    /// The lines, in the order they are shown.
    public let rows: [ResourceRow]
    /// When the facts were read.
    public let takenAt: Date

    /// The list and when it was read.
    public init(rows: [ResourceRow], takenAt: Date) {
        self.rows = rows
        self.takenAt = takenAt
    }
}
