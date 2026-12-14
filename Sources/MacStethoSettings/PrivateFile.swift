import Foundation

/// A small file of the app's own that only its owner can read.
struct PrivateFile {
    private static let largest = 1_000_000

    let url: URL

    /// Reads only an ordinary file of a sensible size, so a pipe or a huge file cannot hang the app.
    func contents() throws -> Data {
        let target = url.resolvingSymlinksInPath()
        let values = try target.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize, size <= Self.largest else {
            throw CocoaError(.fileReadUnknown)
        }
        return try Data(contentsOf: target)
    }

    /// Writes a private file beside this one, then puts it in its place, so the file
    /// is never readable by others and never half written.
    func write(_ data: Data) throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let name = url.deletingPathExtension().lastPathComponent
        let fresh = folder.appending(path: "\(name)-\(UUID().uuidString).tmp")
        let ownerOnly: [FileAttributeKey: Any] = [.posixPermissions: 0o600]
        guard FileManager.default.createFile(atPath: fresh.path, contents: data, attributes: ownerOnly),
            rename(fresh.path, url.path) == 0
        else { throw CocoaError(.fileWriteUnknown) }
    }
}
