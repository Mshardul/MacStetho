import Foundation

/// The folder the activity log lives in: reading, writing and setting aside its file.
struct ActivityFolder: Sendable {
    static let fileName = "activity.bin"
    static let asidePrefix = "activity-aside-"
    private static let largestFile = 100_000_000

    let url: URL

    enum Contents {
        case missing
        case unreadable
        case data(Data)
    }

    private var file: URL { url.appending(path: Self.fileName) }

    /// Reads only an ordinary file of a sensible size. A link, even a broken one, is not mistaken for no file.
    func read() -> Contents {
        guard (try? FileManager.default.attributesOfItem(atPath: file.path)) != nil else { return .missing }
        guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
            values.isRegularFile == true, let size = values.fileSize, size <= Self.largestFile,
            let data = try? Data(contentsOf: file)
        else { return .unreadable }
        return .data(data)
    }

    /// Writes beside the file, flushes to disk, then moves it into place, so the log is never half written.
    func write(_ data: Data) throws {
        try FileManager.default.createDirectory(
            at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        Self.leaveOutOfBackups(url)
        let fresh = url.appending(path: "activity-\(UUID().uuidString).tmp")
        guard FileManager.default.createFile(atPath: fresh.path, contents: nil, attributes: [.posixPermissions: 0o600])
        else { throw ActivityError.unreadable }
        let handle = try FileHandle(forWritingTo: fresh)
        try handle.write(contentsOf: data)
        try handle.synchronize()
        try handle.close()
        guard rename(fresh.path, file.path) == 0 else { throw ActivityError.unreadable }
        Self.leaveOutOfBackups(file)
    }

    /// Moves the file to a new name, never deleting it.
    func setAside(at date: Date) throws {
        let stamp = Int(date.timeIntervalSince1970)
        var number = 0
        var target = url.appending(path: String(format: "\(Self.asidePrefix)\(stamp)-%02d.bin", number))
        while FileManager.default.fileExists(atPath: target.path) {
            number += 1
            target = url.appending(path: String(format: "\(Self.asidePrefix)\(stamp)-%02d.bin", number))
        }
        do {
            try FileManager.default.moveItem(at: file, to: target)
        } catch {
            throw ActivityError.unreadable
        }
    }

    /// The files set aside.
    func asideFiles() -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        return all.filter { $0.lastPathComponent.hasPrefix(Self.asidePrefix) }
    }

    /// Asks macOS to leave it out of backups. It is a request, not a promise.
    private static func leaveOutOfBackups(_ target: URL) {
        var target = target
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? target.setResourceValues(values)
    }
}
