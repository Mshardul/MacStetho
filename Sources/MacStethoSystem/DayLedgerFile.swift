import Foundation
import MacStethoCore

extension DayLedgerFile: DayLedgerClearing {}

/// Today's ledger in a file only its owner can read. Not encrypted; never sent.
///
/// Beside `History/`. Clear history deletes it. The author never reads a real ledger while building.
public struct DayLedgerFile: Sendable {
    private static let largest = 5_000_000

    private let url: URL
    private let processReadInterval: Duration
    private let calendar: Calendar

    /// A ledger file. A missing file loads as an empty ledger for this interval.
    public init(
        file: URL = defaultFile, processReadInterval: Duration, calendar: Calendar = .current
    ) {
        url = file
        self.processReadInterval = processReadInterval
        self.calendar = calendar
    }

    /// Where the app keeps the day ledger, beside the history folder.
    public static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "MacStetho/day-ledger.json")
    }

    /// The saved ledger, or an empty one if there is no file. An unreadable file is left alone.
    public func load() throws -> DayLedger {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return DayLedger(processReadInterval: processReadInterval, calendar: calendar)
        }
        let data = try contents()
        do {
            return try JSONDecoder().decode(DayLedger.self, from: data)
        } catch {
            throw ReadError.unavailable
        }
    }

    /// Writes the ledger in one step, readable only by its owner. A file that cannot be read is never written over.
    public func save(_ ledger: DayLedger) throws {
        _ = try load()
        let data = try JSONEncoder().encode(ledger)
        try write(data)
    }

    /// Deletes the ledger file. Clear history is the caller.
    public func clear() throws {
        do {
            try FileManager.default.removeItem(at: url)
        } catch CocoaError.fileNoSuchFile, CocoaError.fileReadNoSuchFile {
            // There was nothing to clear.
        } catch {
            throw ReadError.unavailable
        }
    }

    /// Reads only an ordinary file of a sensible size.
    private func contents() throws -> Data {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize, size <= Self.largest else {
            throw ReadError.unavailable
        }
        do {
            return try Data(contentsOf: url)
        } catch {
            throw ReadError.unavailable
        }
    }

    /// Writes a private file beside this one, then puts it in its place.
    private func write(_ data: Data) throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let name = url.deletingPathExtension().lastPathComponent
        let fresh = folder.appending(path: "\(name)-\(UUID().uuidString).tmp")
        let ownerOnly: [FileAttributeKey: Any] = [.posixPermissions: 0o600]
        guard FileManager.default.createFile(atPath: fresh.path, contents: data, attributes: ownerOnly) else {
            throw ReadError.unavailable
        }
        guard rename(fresh.path, url.path) == 0 else {
            // Leave no half-finished copy behind. It holds only this app's own ledger.
            try? FileManager.default.removeItem(at: fresh)
            throw ReadError.unavailable
        }
    }
}
