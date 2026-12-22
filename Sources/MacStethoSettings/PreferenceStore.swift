import Foundation

/// The choices made on screen.
public struct Preferences: Codable, Equatable, Sendable {
    /// Whether the doctor's face follows the health of the Mac.
    public var moodFollowsMac: Bool
    /// Whether each completed checkup is saved to the history.
    public var keepHistory: Bool
    /// The choices about checking in the background.
    public var background: BackgroundChoices
    /// The folders that hold the user's projects, named from the home folder (such as `Documents/GitHub`).
    /// `nil` means the user has not chosen, so the guessed list is used.
    public var projectFolders: [String]?

    /// Where projects usually live, named from the home folder. Used until the user chooses.
    public static let guessedProjectFolders = ["Developer", "Projects", "Code", "Documents/GitHub", "Sites"]

    /// The folders to look in for projects, named from the home folder: the chosen ones, or the guess.
    public var projectFoldersInUse: [String] {
        projectFolders ?? Self.guessedProjectFolders
    }

    /// The choices of a user who changed nothing, unless told otherwise.
    public init(
        moodFollowsMac: Bool = true, keepHistory: Bool = true, background: BackgroundChoices = .init(),
        projectFolders: [String]? = nil
    ) {
        self.moodFollowsMac = moodFollowsMac
        self.keepHistory = keepHistory
        self.background = background
        self.projectFolders = projectFolders
    }

    /// Reads a file saved before a choice existed: the choice takes its usual value.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        moodFollowsMac = try values.decode(Bool.self, forKey: .moodFollowsMac)
        keepHistory = try values.decodeIfPresent(Bool.self, forKey: .keepHistory) ?? true
        background = try values.decodeIfPresent(BackgroundChoices.self, forKey: .background) ?? BackgroundChoices()
        projectFolders = try values.decodeIfPresent([String].self, forKey: .projectFolders)
    }
}

/// Keeps the choices made on screen.
public protocol PreferenceStoring: Sendable {
    /// The saved choices. Fails if there is a file that cannot be read.
    func load() async throws -> Preferences
    /// Replaces the saved choices.
    func save(_ preferences: Preferences) async throws
}

/// The choices in a file that only the app writes.
public struct PreferenceStore: PreferenceStoring {
    private static let version = 1

    private let file: PrivateFile

    /// A store in one file.
    public init(file: URL) {
        self.file = PrivateFile(url: file)
    }

    /// Where the app keeps the choices.
    public static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "MacStetho/preferences.json")
    }

    /// The saved choices, the usual ones if there is no file.
    @concurrent
    public func load() async throws -> Preferences {
        do {
            let data = try file.contents()
            guard try JSONDecoder().decode(Header.self, from: data).version == Self.version else {
                throw CocoaError(.fileReadUnknown)
            }
            return try JSONDecoder().decode(Preferences.self, from: data)
        } catch CocoaError.fileReadNoSuchFile {
            return Preferences()
        }
    }

    /// Writes the choices in one step. A file that cannot be read is never written over.
    @concurrent
    public func save(_ preferences: Preferences) async throws {
        _ = try await load()
        let saved = Saved(
            version: Self.version, moodFollowsMac: preferences.moodFollowsMac, keepHistory: preferences.keepHistory,
            background: preferences.background, projectFolders: preferences.projectFolders)
        try file.write(JSONEncoder().encode(saved))
    }

    private struct Header: Decodable {
        let version: Int
    }

    private struct Saved: Encodable {
        let version: Int
        let moodFollowsMac: Bool
        let keepHistory: Bool
        let background: BackgroundChoices
        let projectFolders: [String]?
    }
}
