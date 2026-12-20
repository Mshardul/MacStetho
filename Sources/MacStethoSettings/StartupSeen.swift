import Foundation

/// Labels of startup items that have already been seen switched on.
public struct StartupSeen: Equatable, Sendable, Codable {
    /// Whether the first successful read has already been taken.
    public var baselineTaken: Bool
    /// Labels seen switched on. A label stays after the item is gone or switched off.
    public var labelsOn: Set<String>

    /// A seen list.
    public init(baselineTaken: Bool = false, labelsOn: Set<String> = []) {
        self.baselineTaken = baselineTaken
        self.labelsOn = labelsOn
    }
}

/// Keeps the labels of startup items already seen switched on.
public protocol StartupSeenStoring: Sendable {
    /// Nil when there is no file yet. Throws when a file exists and cannot be read.
    func load() async throws -> StartupSeen?
    /// Replaces the saved list.
    func save(_ seen: StartupSeen) async throws
}

/// A seen list held in memory, for tests and for a collector given no file.
public actor InMemoryStartupSeenStore: StartupSeenStoring {
    private var seen: StartupSeen?
    /// When true, `load` throws and leaves the list as it is.
    public var failLoad = false
    /// When true, `save` throws and leaves the list as it is.
    public var failSave = false

    /// A store that starts with no list, or with `seen`.
    public init(_ seen: StartupSeen? = nil) {
        self.seen = seen
    }

    /// Makes the next loads throw.
    public func setFailLoad(_ fail: Bool) {
        failLoad = fail
    }

    /// Makes the next saves throw.
    public func setFailSave(_ fail: Bool) {
        failSave = fail
    }

    /// The list, or nil if none has been saved.
    public func load() async throws -> StartupSeen? {
        if failLoad { throw CocoaError(.fileReadUnknown) }
        return seen
    }

    /// Replaces the list.
    public func save(_ seen: StartupSeen) async throws {
        if failSave { throw CocoaError(.fileWriteUnknown) }
        self.seen = seen
    }
}
