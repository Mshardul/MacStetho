import Foundation
import MacStethoCore

/// A finding the user asked to be left alone, as it was then.
public struct IgnoredFinding: Codable, Equatable, Identifiable, Sendable {
    /// The finding's identity.
    public let id: String
    /// The check that found it.
    public let checkID: String
    /// Its title, to show when no current finding matches.
    public let title: String
    /// The worst level the user chose to ignore.
    public let level: Level
    /// When it was ignored.
    public let date: Date

    /// An ignored finding.
    public init(id: String, checkID: String, title: String, level: Level, date: Date) {
        self.id = id
        self.checkID = checkID
        self.title = title
        self.level = level
        self.date = date
    }
}

/// Keeps the ignore list.
public protocol IgnoreStoring: Sendable {
    /// The saved entries. Fails if there is a list that cannot be read.
    func load() async throws -> [IgnoredFinding]
    /// Replaces the saved entries.
    func save(_ entries: [IgnoredFinding]) async throws
    /// Sets the present list aside, so an empty one can begin.
    func startNew() async throws
}

/// The ignore list in a file that only its owner can read.
public struct IgnoreStore: IgnoreStoring {
    private static let version = 1
    private static let largestFile = 1_000_000

    private let file: URL

    /// A store in one file.
    public init(file: URL) {
        self.file = file
    }

    /// Where the app keeps the list.
    public static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "MacStetho/ignored.json")
    }

    /// The saved entries, none if there is no file.
    @concurrent
    public func load() async throws -> [IgnoredFinding] {
        do {
            let data = try contents()
            guard try JSONDecoder().decode(Header.self, from: data).version == Self.version else {
                throw CocoaError(.fileReadUnknown)
            }
            return try JSONDecoder().decode(Saved.self, from: data).entries
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
    }

    /// Writes the entries in one step. A list from a newer version is never written over.
    @concurrent
    public func save(_ entries: [IgnoredFinding]) async throws {
        if let data = try? contents(), let header = try? JSONDecoder().decode(Header.self, from: data),
            header.version > Self.version
        {
            throw CocoaError(.fileWriteUnknown)
        }
        try write(JSONEncoder().encode(Saved(version: Self.version, entries: entries)))
    }

    /// Writes a private file beside the list, then puts it in the list's place, so the list
    /// is never readable by others and never half written.
    private func write(_ data: Data) throws {
        let folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let fresh = folder.appending(path: "ignored-\(UUID().uuidString).tmp")
        let ownerOnly: [FileAttributeKey: Any] = [.posixPermissions: 0o600]
        guard FileManager.default.createFile(atPath: fresh.path, contents: data, attributes: ownerOnly),
            rename(fresh.path, file.path) == 0
        else { throw CocoaError(.fileWriteUnknown) }
    }

    /// Renames the present file. Nothing is deleted.
    @concurrent
    public func startNew() async throws {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let aside = file.deletingLastPathComponent().appending(path: "ignored-old-\(UUID().uuidString).json")
        try FileManager.default.moveItem(at: file, to: aside)
    }

    /// Reads only an ordinary file of a sensible size, so a pipe or a huge file cannot hang the app.
    private func contents() throws -> Data {
        let target = file.resolvingSymlinksInPath()
        let values = try target.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize, size <= Self.largestFile else {
            throw CocoaError(.fileReadUnknown)
        }
        return try Data(contentsOf: target)
    }

    private struct Header: Decodable {
        let version: Int
    }

    private struct Saved: Codable {
        let version: Int
        let entries: [IgnoredFinding]
    }
}
