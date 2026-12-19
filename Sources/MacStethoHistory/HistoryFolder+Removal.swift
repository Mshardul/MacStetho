import Foundation

/// The only place where the history removes files: its own history file and the files it set aside, and only
/// when the user chose "Clear history" and confirmed. Nothing else is removed, and nothing is removed by itself.
extension HistoryFolder {
    /// Deletes the history file and every set-aside file.
    func removeEverything() throws {
        do {
            let files = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
            for file in files
            where file.lastPathComponent == Self.fileName || file.lastPathComponent.hasPrefix(Self.asidePrefix) {
                try FileManager.default.removeItem(at: file)
            }
        } catch CocoaError.fileReadNoSuchFile {
            // There was nothing to clear.
        } catch {
            throw HistoryError.unreadable
        }
    }
}
