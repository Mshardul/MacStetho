import Foundation
import MacStethoCore

/// A well-known developer tool cache that rebuilds by itself.
public enum CacheKind: String, CaseIterable, Sendable {
    case xcodeBuildData, npm, pnpmStore, yarn, pip, cocoaPods, gradle, homebrew
}

/// A cache the reader found.
public struct CacheFound: Sendable {
    /// Which tool's cache it is.
    public let kind: CacheKind
    /// Where it is.
    public let location: URL
    /// How much space it holds.
    public let bytes: Int64

    /// Whether the cache is a link to somewhere else.
    public let isLink: Bool

    /// A cache with its size.
    public init(kind: CacheKind, location: URL, bytes: Int64, isLink: Bool) {
        self.kind = kind
        self.location = location
        self.bytes = bytes
        self.isLink = isLink
    }
}

/// A build folder the finder found inside a project.
public struct BuildFolderFound: Sendable {
    /// The project folder's name only, never its path.
    public let project: String
    /// The build folder's own name, such as `node_modules`.
    public let folder: String
    /// The names of the other things in the project folder, such as `package.json`.
    public let siblings: Set<String>
    /// Where the build folder is.
    public let location: URL
    /// How much space it holds.
    public let bytes: Int64
    /// Whether the build folder is a link to somewhere else.
    public let isLink: Bool

    /// A build folder with its project and size.
    public init(
        project: String, folder: String, siblings: Set<String>, location: URL, bytes: Int64, isLink: Bool
    ) {
        self.project = project
        self.folder = folder
        self.siblings = siblings
        self.location = location
        self.bytes = bytes
        self.isLink = isLink
    }
}

/// Finds the developer tool caches.
public protocol CacheReading: Sendable {
    /// The caches that exist and their sizes.
    func caches() async throws -> [CacheFound]
}

/// Finds build folders inside project folders.
public protocol BuildFolderFinding: Sendable {
    /// The build folders found inside `folders`.
    func buildFolders(in folders: [URL]) async throws -> [BuildFolderFound]
}

/// What the check read.
public struct DeveloperFacts: Sendable {
    /// The caches found.
    public let caches: [CacheFound]
    /// The build folders found.
    public let builds: [BuildFolderFound]

    /// What was found.
    public init(caches: [CacheFound], builds: [BuildFolderFound]) {
        self.caches = caches
        self.builds = builds
    }
}
