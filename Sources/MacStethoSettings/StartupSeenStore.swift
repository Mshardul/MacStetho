import Foundation

/// The seen list in a file that only the app writes.
public struct StartupSeenStore: StartupSeenStoring {
    private static let version = 1

    private let file: PrivateFile

    /// A store in one file.
    public init(file: URL) {
        self.file = PrivateFile(url: file)
    }

    /// Where the app keeps the seen list.
    public static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "MacStetho/startup-seen.json")
    }

    /// The saved list, or nil if there is no file.
    @concurrent
    public func load() async throws -> StartupSeen? {
        do {
            let data = try file.contents()
            let saved = try JSONDecoder().decode(Saved.self, from: data)
            guard saved.version == Self.version else { throw CocoaError(.fileReadUnknown) }
            return StartupSeen(baselineTaken: saved.baselineTaken, labelsOn: Set(saved.labelsOn))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    /// Writes the list in one step. A file that cannot be read is never written over.
    @concurrent
    public func save(_ seen: StartupSeen) async throws {
        _ = try await load()
        let saved = Saved(
            version: Self.version, baselineTaken: seen.baselineTaken, labelsOn: seen.labelsOn.sorted())
        try file.write(JSONEncoder().encode(saved))
    }

    private struct Saved: Codable {
        let version: Int
        let baselineTaken: Bool
        let labelsOn: [String]
    }
}
