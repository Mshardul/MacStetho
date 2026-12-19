import Foundation

/// The folder the history lives in: reading, writing and setting aside its files.
struct HistoryFolder: Sendable {
    static let fileName = "history.bin"
    static let asidePrefix = "history-aside-"
    private static let largestFile = 300_000_000

    let url: URL

    enum Contents {
        case missing
        case unreadable
        case data(Data)
    }

    private var file: URL { url.appending(path: Self.fileName) }

    /// Reads only an ordinary file of a sensible size. It looks at the item itself, so a link, even a
    /// broken one, is not mistaken for no file.
    func read() -> Contents {
        guard (try? FileManager.default.attributesOfItem(atPath: file.path)) != nil else { return .missing }
        guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
            values.isRegularFile == true, let size = values.fileSize, size <= Self.largestFile,
            let data = try? Data(contentsOf: file)
        else { return .unreadable }
        return .data(data)
    }

    /// Writes beside the file, flushes to disk, then moves it into place, so the history is never half written.
    func write(_ data: Data) throws {
        try prepare()
        let fresh = url.appending(path: "history-\(UUID().uuidString).tmp")
        guard FileManager.default.createFile(atPath: fresh.path, contents: nil, attributes: [.posixPermissions: 0o600])
        else { throw HistoryError.unreadable }
        let handle = try FileHandle(forWritingTo: fresh)
        try handle.write(contentsOf: data)
        try handle.synchronize()
        try handle.close()
        guard rename(fresh.path, file.path) == 0 else { throw HistoryError.unreadable }
        Self.leaveOutOfBackups(file)
    }

    /// Moves the file to a new name, never deleting it. The number keeps two files set aside in one second
    /// in the order they were set aside.
    func setAside(at date: Date) throws {
        let stamp = Self.stamp(date)
        var number = 0
        var target = url.appending(path: String(format: "\(Self.asidePrefix)\(stamp)-%02d.bin", number))
        while FileManager.default.fileExists(atPath: target.path) {
            number += 1
            target = url.appending(path: String(format: "\(Self.asidePrefix)\(stamp)-%02d.bin", number))
        }
        do {
            try FileManager.default.moveItem(at: file, to: target)
        } catch {
            throw HistoryError.unreadable
        }
    }

    /// The files set aside, oldest first.
    func asideFiles() -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        return all.filter { $0.lastPathComponent.hasPrefix(Self.asidePrefix) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func prepare() throws {
        try FileManager.default.createDirectory(
            at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        Self.leaveOutOfBackups(url)
        let marker = url.appending(path: ".metadata_never_index")
        if !FileManager.default.fileExists(atPath: marker.path) {
            FileManager.default.createFile(atPath: marker.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
    }

    /// Asks macOS to leave it out of backups. It is a request, not a promise.
    private static func leaveOutOfBackups(_ target: URL) {
        var target = target
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? target.setResourceValues(values)
    }

    private static func stamp(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents(in: .gmt, from: date)
        return String(
            format: "%04d%02d%02d-%02d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, parts.hour ?? 0,
            parts.minute ?? 0, parts.second ?? 0)
    }
}
