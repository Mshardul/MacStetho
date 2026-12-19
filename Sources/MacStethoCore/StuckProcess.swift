import Foundation

/// A process that stayed above the processor limit in every sample. Its name and start time tell it from every
/// other process, so a restart is another process.
public struct StuckProcess: Equatable, Hashable, Sendable {
    /// The executable's name.
    public let name: String
    /// When it started.
    public let startedAt: Date
    /// The app it belongs to, if any.
    public let ownerName: String?

    /// A stuck process.
    public init(name: String, startedAt: Date, ownerName: String?) {
        self.name = name
        self.startedAt = startedAt
        self.ownerName = ownerName
    }

    /// A stable id for the problem this process makes. It holds a name and a time, never a path.
    public var id: String {
        "processor.stuck.\(name).\(Int(startedAt.timeIntervalSince1970))"
    }
}
