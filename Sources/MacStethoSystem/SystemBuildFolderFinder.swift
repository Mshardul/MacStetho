import DeveloperLeftoversCheck
import Foundation
import MacStethoCore

/// Finds build folders in the real project folders. Checked by hand, never by tests.
public struct SystemBuildFolderFinder: BuildFolderFinding {
    /// A finder of the build folders the recogniser knows.
    public init() {}

    /// The build folders inside `folders`, searched shallowly. A folder that does not exist is skipped. Throws
    /// `ReadError.permissionDenied` only when every folder that exists could not be read for lack of permission.
    @concurrent
    public func buildFolders(in folders: [URL]) async throws -> [BuildFolderFound] {
        let walk = BuildFolderWalk(
            names: Recognition.buildFolderNames, list: { try DiskWalk.entries(in: $0) },
            size: { try DiskWalk.size(of: $0) })
        return try walk.find(in: folders)
    }
}

/// The search itself, with the disk given, so its limits can be checked with made-up folders.
struct BuildFolderWalk {
    /// How many folder levels below each given folder are looked into.
    static let deepest = 3
    /// At most this many folder entries are read in one search, so a huge tree cannot hang the app.
    static let entryCap = 50_000

    /// The folder names that are build folders.
    let names: Set<String>
    /// What is inside a real folder. Throws a `ReadProblem`; never opens a link.
    let list: (URL) throws -> [FolderEntry]
    /// The space inside a real folder, never through a link.
    let size: (URL) throws -> Int64

    /// Each build folder once, even when given folders overlap. It never goes into a build folder, a `.git`
    /// folder or a link, and stops once `entryCap` entries have been read.
    func find(in roots: [URL]) throws -> [BuildFolderFound] {
        var state = State(budget: Self.entryCap)
        for root in roots {
            var queue = [(folder: root.standardizedFileURL, depth: 0)]
            var next = 0
            while next < queue.count, state.budget > 0 {
                try Task.checkCancellation()
                let (folder, depth) = queue[next]
                next += 1
                guard state.visited.insert(Self.key(folder)).inserted,
                    let entries = open(folder, isGiven: depth == 0, state: &state)
                else { continue }
                state.budget -= entries.count
                for entry in entries where isBuildFolder(entry) {
                    guard state.reported.insert(Self.key(entry.url)).inserted else { continue }
                    state.found.append(report(entry, in: folder, beside: entries))
                }
                guard depth < Self.deepest else { continue }
                for entry in entries where entry.isFolder && !names.contains(entry.name) && entry.name != ".git" {
                    queue.append((entry.url.standardizedFileURL, depth + 1))
                }
            }
        }
        if state.opened > 0, state.denied == state.opened { throw ReadError.permissionDenied }
        return state.found
    }

    /// What one search has done so far.
    private struct State {
        var budget: Int
        var visited = Set<String>()
        var reported = Set<String>()
        var found: [BuildFolderFound] = []
        /// Given folders that exist and were tried.
        var opened = 0
        /// Given folders the Mac would not let the app read.
        var denied = 0
    }

    /// What is in a folder, or nil if it is missing, not a real folder or cannot be read. Counts the given
    /// folders that exist, and those refused for lack of permission.
    private func open(_ folder: URL, isGiven: Bool, state: inout State) -> [FolderEntry]? {
        do {
            let entries = try list(folder)
            if isGiven { state.opened += 1 }
            return entries
        } catch ReadProblem.missing, ReadProblem.notAFolder {
            return nil
        } catch {
            if isGiven {
                state.opened += 1
                if error as? ReadProblem == .noPermission { state.denied += 1 }
            }
            return nil
        }
    }

    private func isBuildFolder(_ entry: FolderEntry) -> Bool {
        names.contains(entry.name) && (entry.isFolder || entry.isLink)
    }

    /// A link is never sized, so it counts nothing. A folder that cannot be sized, or is too large to size within
    /// the budget, counts nothing too, and the check does not offer an item of 0 bytes.
    private func report(_ entry: FolderEntry, in project: URL, beside entries: [FolderEntry]) -> BuildFolderFound {
        let bytes = entry.isLink ? 0 : ((try? size(entry.url)) ?? 0)
        return BuildFolderFound(
            project: project.lastPathComponent, folder: entry.name,
            siblings: Set(entries.map(\.name).filter { $0 != entry.name }), location: entry.url, bytes: bytes,
            isLink: entry.isLink)
    }

    /// The same place gives the same key, with or without a trailing slash.
    private static func key(_ url: URL) -> String {
        url.standardizedFileURL.pathComponents.joined(separator: "/")
    }
}
