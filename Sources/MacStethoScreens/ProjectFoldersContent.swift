import Foundation

/// The words of Settings > Folders > Project folders, as the approved mockup has them.
public enum ProjectFolderWords {
    /// The section's title.
    public static let title = "Project folders"
    /// The section's one-line note.
    public static let note = "Where I look for build folders."
    /// The note beside each folder.
    public static let rowNote = "Searched for build folders."
    /// The button beside each folder.
    public static let remove = "Remove"
    /// The button under the list.
    public static let add = "Add a folder"
    /// The row shown when the list is empty.
    public static let emptyName = "No project folders"
    /// The note of the empty row.
    public static let emptyNote = "I will not look for build folders."
    static let lookTitle = "Where I look for builds"
    static let lookText =
        "I look inside these folders, a few levels down, for build folders you can clear. I never touch your own code. "
        + "If I look in Documents, macOS may ask you first. Say no and I just skip that folder."
    static let nowhereTitle = "Nowhere to look"
    static let nowhereText = "Without a folder I will not find build folders. Add one when you are ready."
}

/// Settings > Folders: the folders searched for build folders. Each is named from the home folder and shown by
/// its folder name only, never as a full path.
public struct ProjectFoldersContent: Equatable, Sendable {
    /// One folder.
    public struct Row: Equatable, Identifiable, Sendable {
        /// The folder named from the home folder, such as "Documents/GitHub". Sent back to remove it.
        public let id: String
        /// The folder's own name, such as "GitHub".
        public let name: String
    }

    /// The folders, in the order kept.
    public let rows: [Row]
    /// Whether the list is the first guess, not one the user changed.
    public let isGuess: Bool

    /// The list from folders named from the home folder.
    public init(folders: [String] = [], isGuess: Bool = true) {
        rows = folders.map { Row(id: $0, name: $0.split(separator: "/").last.map(String.init) ?? $0) }
        self.isGuess = isGuess
    }

    /// What the doctor says beside the list.
    public var speech: Speech {
        rows.isEmpty
            ? Speech(headline: ProjectFolderWords.nowhereTitle, body: ProjectFolderWords.nowhereText)
            : Speech(headline: ProjectFolderWords.lookTitle, body: ProjectFolderWords.lookText)
    }

    /// A typed folder named from the home folder, tidied; nil when it is empty, a full path, starts at the home
    /// sign, or steps up with "..".
    static func accepted(_ typed: String) -> String? {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.hasPrefix("/"), !trimmed.hasPrefix("~") else { return nil }
        let parts = trimmed.split(separator: "/").map(String.init)
        guard !parts.isEmpty, !parts.contains("..") else { return nil }
        return parts.joined(separator: "/")
    }
}

/// What the Project folders commands do.
extension ScanModel {
    /// The Project folders section as it is now.
    var projectFoldersContent: ProjectFoldersContent {
        ProjectFoldersContent(folders: choices.projectFolders, isGuess: choices.current.projectFolders == nil)
    }

    /// Removes or adds a folder. Changing the guess list saves it as the user's own; removing the last folder
    /// keeps an empty list, which is not the guess. A folder already there, or a name that is refused, changes
    /// nothing. Returns whether the command was one of these.
    func changeProjectFolders(_ command: Command) -> Bool {
        var folders = choices.projectFolders
        switch command {
        case .removeProjectFolder(let id):
            guard folders.contains(id) else { return true }
            folders.removeAll { $0 == id }
        case .addProjectFolder(let typed):
            guard let name = ProjectFoldersContent.accepted(typed), !folders.contains(name) else { return true }
            folders.append(name)
        default:
            return false
        }
        choices.setProjectFolders(folders)
        return true
    }
}
