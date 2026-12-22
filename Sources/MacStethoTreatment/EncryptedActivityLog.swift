import CryptoKit
import Foundation
import MacStethoHistory

/// The activity log in one encrypted file in the app's own folder, readable only by its owner.
///
/// It keeps the newest `ActivityLimits.newestKept` entries. A file that cannot be read is set aside under a
/// new name, never overwritten. A key that is only unavailable for now changes nothing. After three files are
/// set aside the log pauses, and `append` throws until the user clears the files.
public actor EncryptedActivityLog: ActivityLogging {
    private static let asideLimit = 3

    private let folder: ActivityFolder
    private let keys: any KeyProviding
    private let now: @Sendable () -> Date

    /// A log in this folder, locked with this key.
    public init(folder: URL, key: any KeyProviding, now: @escaping @Sendable () -> Date = Date.init) {
        self.folder = ActivityFolder(url: folder)
        keys = key
        self.now = now
    }

    /// Where the app keeps the log.
    public static var defaultFolder: URL {
        URL.applicationSupportDirectory.appending(path: "MacStetho/Activity")
    }

    /// Adds entries, drops the oldest beyond the bound, and writes the file in one step.
    public func append(_ entries: [ActivityEntry]) async throws {
        let all = try await load()
        let kept = Array((all + entries).sorted { $0.at < $1.at }.suffix(ActivityLimits.newestKept))
        do {
            let existing = try await keys.existingKey()
            let key = if let existing { existing } else { try await keys.createKey() }
            try folder.write(Envelope.seal(kept, key: key))
        } catch HistoryError.notAvailableNow {
            throw ActivityError.notAvailableNow
        } catch {
            throw ActivityError.unreadable
        }
    }

    /// Every kept entry, oldest first.
    public func entries() async throws -> [ActivityEntry] {
        try await load().sorted { $0.at < $1.at }
    }

    /// The bytes freed since this time. Only entries removed by delete count: an item moved to the Trash frees
    /// nothing until the Trash is emptied.
    public func freedBytes(since: Date) async throws -> Int64 {
        try await load().filter { $0.at >= since && $0.result == .removed && $0.method == .delete }
            .reduce(0) { $0 + $1.bytes }
    }

    /// The entries in the file. A missing file is an empty log. A file that cannot be opened with the right
    /// key is set aside and the log starts again, but a key that is only unavailable changes nothing.
    private func load() async throws -> [ActivityEntry] {
        let data: Data
        switch folder.read() {
        case .missing: return []
        case .unreadable: return try setAside()
        case .data(let found): data = found
        }
        guard Envelope.isKnown(data) else { return try setAside() }
        let key: SymmetricKey?
        do {
            key = try await keys.existingKey()
        } catch {
            throw ActivityError.notAvailableNow
        }
        guard let key, let entries = Envelope.open(data, key: key) else { return try setAside() }
        return entries
    }

    /// Moves an unreadable file out of the way. After three such files the next one is left alone and this
    /// throws, because nothing is deleted without the user's click.
    private func setAside() throws -> [ActivityEntry] {
        guard folder.asideFiles().count < Self.asideLimit else { throw ActivityError.unreadable }
        try folder.setAside(at: now())
        return []
    }
}

/// How the entries are locked: a header that is checked with them, then the sealed entries.
private enum Envelope {
    private static let magic = Data("MacStethoActivity".utf8)
    private static let version: UInt8 = 1
    private static let header = magic + [version]

    static func isKnown(_ data: Data) -> Bool {
        data.count > header.count && data.prefix(magic.count) == magic && data[magic.count] <= version
    }

    static func seal(_ entries: [ActivityEntry], key: SymmetricKey) throws -> Data {
        let sealed = try AES.GCM.seal(JSONEncoder().encode(entries), using: key, authenticating: header)
        guard let combined = sealed.combined else { throw ActivityError.unreadable }
        return header + combined
    }

    static func open(_ data: Data, key: SymmetricKey) -> [ActivityEntry]? {
        guard let box = try? AES.GCM.SealedBox(combined: data.dropFirst(header.count)),
            let plain = try? AES.GCM.open(box, using: key, authenticating: header)
        else { return nil }
        return try? JSONDecoder().decode([ActivityEntry].self, from: plain)
    }
}
