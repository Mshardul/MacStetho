import CryptoKit
import Foundation
import MacStethoSettings

/// Gives the key that locks the history.
public protocol KeyProviding: Sendable {
    /// The key, or `nil` if there is none. Throws `HistoryError.notAvailableNow` when the Keychain is locked,
    /// or refuses or cannot answer, so a good history is not mistaken for a lost one.
    func existingKey() async throws -> SymmetricKey?
    /// Makes and keeps a new key.
    func createKey() async throws -> SymmetricKey
}

/// The history in one encrypted file in the app's own folder, readable only by its owner.
///
/// It is rewritten after every checkup and read only when asked. A file that cannot be read is set aside
/// under a new name, never overwritten. A key that is only unavailable for now changes nothing.
public actor EncryptedHistoryFile: HistoryStoring {
    private struct Kept {
        var count = 0
        var oldest: Date?
        var bytes = 0
    }

    private static let asideLimit = 3

    private let folder: HistoryFolder
    private let keys: any KeyProviding
    private let now: @Sendable () -> Date
    private var lastTryFailed = false
    private var savingStopped = false
    private var isPaused = false
    private var kept: Kept?

    /// A history in this folder, locked with this key.
    public init(folder: URL, key: any KeyProviding, now: @escaping @Sendable () -> Date = Date.init) {
        self.folder = HistoryFolder(url: folder)
        keys = key
        self.now = now
    }

    /// Where the app keeps the history.
    public static var defaultFolder: URL {
        URL.applicationSupportDirectory.appending(path: "MacStetho/History")
    }

    /// Adds a checkup, applies the limits, and writes the file in one step.
    public func append(_ point: HistoryPoint, limits: HistoryLimits) async throws -> HistorySummary {
        try await append([point], limits: limits)
    }

    /// Adds several checkups and writes the file once.
    public func append(_ points: [HistoryPoint], limits: HistoryLimits) async throws -> HistorySummary {
        let rules = HistoryRetention(now: now(), limits: limits) { Envelope.size(of: $0) }
        let result = rules.adding(points, to: try await load())
        // An unreadable file that cannot be set aside is left where it is, so nothing is written over it.
        if isPaused { return summarised() }
        if result.savingStopped {
            savingStopped = true
            return summarised()
        }
        do {
            let existing = try await keys.existingKey()
            let key = if let existing { existing } else { try await keys.createKey() }
            let data = try Envelope.seal(result.kept, key: key)
            try folder.write(data)
            kept = Kept(count: result.kept.count, oldest: result.kept.map(\.takenAt).min(), bytes: data.count)
        } catch HistoryError.notAvailableNow {
            lastTryFailed = true
            throw HistoryError.notAvailableNow
        } catch {
            throw HistoryError.unreadable
        }
        savingStopped = false
        lastTryFailed = false
        return summarised()
    }

    /// The checkups since this time, oldest first.
    public func points(since: Date) async throws -> [HistoryPoint] {
        try await load().filter { $0.takenAt >= since }.sorted { $0.takenAt < $1.takenAt }
    }

    /// What is kept. It reads the file once, and then remembers the numbers.
    public func summary() async -> HistorySummary {
        if kept == nil { _ = try? await load() }
        return summarised()
    }

    /// Deletes the history and every set-aside file.
    public func clear() async throws {
        try folder.removeEverything()
        kept = Kept()
        savingStopped = false
        isPaused = false
        lastTryFailed = false
    }

    /// The points in the file. A missing file is an empty history. A file that cannot be opened with the right
    /// key is set aside and the history starts again, but a key that is only unavailable changes nothing.
    private func load() async throws -> [HistoryPoint] {
        isPaused = false
        let data: Data
        switch folder.read() {
        case .missing:
            kept = Kept()
            return []
        case .unreadable:
            try setAside()
            return []
        case .data(let found):
            data = found
        }
        guard Envelope.isKnown(data) else {
            try setAside()
            return []
        }
        let key: SymmetricKey?
        do {
            key = try await keys.existingKey()
            lastTryFailed = false
        } catch {
            lastTryFailed = true
            throw HistoryError.notAvailableNow
        }
        guard let key, let points = Envelope.open(data, key: key) else {
            try setAside()
            return []
        }
        kept = Kept(count: points.count, oldest: points.map(\.takenAt).min(), bytes: data.count)
        return points
    }

    /// Moves an unreadable file out of the way. After three such files the next one is left alone and the
    /// history pauses, because nothing is deleted without the user's click.
    private func setAside() throws {
        kept = Kept()
        guard folder.asideFiles().count < Self.asideLimit else {
            isPaused = true
            return
        }
        try folder.setAside(at: now())
    }

    private func summarised() -> HistorySummary {
        let state: HistoryState
        if lastTryFailed {
            state = .notAvailableNow
        } else if isPaused {
            state = .pausedUntilCleared
        } else if savingStopped {
            state = .savingStopped
        } else if !folder.asideFiles().isEmpty {
            state = .olderSetAside
        } else {
            state = .ready
        }
        return HistorySummary(
            state: state, pointCount: kept?.count ?? 0, oldest: kept?.oldest, bytes: kept?.bytes ?? 0)
    }
}

/// How the points are locked: a header that is checked with them, then the sealed points.
private enum Envelope {
    private static let magic = Data("MacStethoHistory".utf8)
    private static let version: UInt8 = 1
    private static let header = magic + [version]

    /// Whether the data starts like a history of a version this app knows.
    static func isKnown(_ data: Data) -> Bool {
        data.count > header.count && data.prefix(magic.count) == magic && data[magic.count] <= version
    }

    static func seal(_ points: [HistoryPoint], key: SymmetricKey) throws -> Data {
        let sealed = try AES.GCM.seal(JSONEncoder().encode(points), using: key, authenticating: header)
        guard let combined = sealed.combined else { throw HistoryError.unreadable }
        return header + combined
    }

    static func open(_ data: Data, key: SymmetricKey) -> [HistoryPoint]? {
        guard let box = try? AES.GCM.SealedBox(combined: data.dropFirst(header.count)),
            let plain = try? AES.GCM.open(box, using: key, authenticating: header)
        else { return nil }
        return try? JSONDecoder().decode([HistoryPoint].self, from: plain)
    }

    static func size(of points: [HistoryPoint]) -> Int {
        ((try? JSONEncoder().encode(points).count) ?? 0) + 64
    }
}
