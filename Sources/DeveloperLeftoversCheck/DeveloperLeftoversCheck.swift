import Foundation
import MacStethoCore
import MacStethoSettings

/// Finds developer caches and build folders that can be cleaned up.
public struct DeveloperLeftoversCheck: Check {
    private let caches: any CacheReading
    private let builds: any BuildFolderFinding
    private let folders: @Sendable () async -> [URL]

    /// Stable identity of the check.
    public let id = "developerLeftovers"
    /// The part of the Mac it looks at.
    public let area = Area.disk
    /// What the shareable report calls the check.
    public let name: StaticString = "developer leftovers"

    /// A check that reads caches, and build folders inside `folders`.
    public init(caches: any CacheReading, builds: any BuildFolderFinding, folders: [URL]) {
        self.init(caches: caches, builds: builds, folders: { folders })
    }

    /// A check that reads caches, and build folders inside the folders `folders` gives when the check runs, so
    /// a choice saved after the check was made is followed.
    public init(
        caches: any CacheReading, builds: any BuildFolderFinding, folders: @escaping @Sendable () async -> [URL]
    ) {
        self.caches = caches
        self.builds = builds
        self.folders = folders
    }

    /// Reads the caches and the build folders. One that cannot be read does not hide what the other found, such
    /// as caches when the user said no to reading Documents. Only when both fail is it "could not check", with
    /// the caches' reason.
    public func collect() async throws -> DeveloperFacts {
        let foundCaches: [CacheFound]?
        let cacheError: (any Error)?
        do {
            (foundCaches, cacheError) = (try await caches.caches(), nil)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            (foundCaches, cacheError) = (nil, error)
        }
        let foundBuilds: [BuildFolderFound]?
        do {
            foundBuilds = try await builds.buildFolders(in: folders())
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if let cacheError { throw cacheError }
            foundBuilds = nil
        }
        return DeveloperFacts(caches: foundCaches ?? [], builds: foundBuilds ?? [])
    }

    /// One finding per cache kind, one for marked build folders and one for the others.
    public func judge(_ facts: DeveloperFacts) -> [Finding] {
        let all = items(facts)
        return groups(all).compactMap { finding(id: $0.id, title: $0.title, text: $0.text, items: $0.items) }
    }

    /// The items a cleanup could remove.
    public func cleanup(_ facts: DeveloperFacts) -> [CleanupItem] {
        items(facts)
    }

    private struct Group {
        let id: String
        let title: String
        let text: String
        let items: [CleanupItem]
    }

    private func groups(_ all: [CleanupItem]) -> [Group] {
        let cacheGroups = CacheKind.allCases.map { kind in
            Group(
                id: Self.cacheID(kind), title: kind.displayName, text: kind.lossExplanation,
                items: all.filter { $0.findingID == Self.cacheID(kind) })
        }
        let marked = Group(
            id: Self.markedID, title: "Build folders",
            text: "I found build folders that your projects make again. Nothing you wrote is in them. "
                + "The next build or install of each project takes longer.",
            items: all.filter { $0.findingID == Self.markedID })
        let other = Group(
            id: Self.otherID, title: "Other build folders",
            text: "I found folders that look like build output, but I am not sure. I would move them to the Trash. "
                + "If you wrote anything in them, it would be gone until you put it back.",
            items: all.filter { $0.findingID == Self.otherID })
        return cacheGroups + [marked, other]
    }

    private func finding(id: String, title: String, text: String, items: [CleanupItem]) -> Finding? {
        guard !items.isEmpty else { return nil }
        let total = items.reduce(into: Int64(0)) { $0 += $1.bytes }
        let risks = Set(items.map(\.risk))
        let risk: Risk = risks.contains(.risky) ? .risky : risks.contains(.careful) ? .careful : .safe
        return Finding(
            id: id, area: area, level: .needsAttention, title: title, explanation: text,
            metrics: [Metric(name: "bytes", value: Double(total), unit: .bytes)],
            actions: [Action(id: "treat.\(id)", title: "Clean up", risk: risk)])
    }

    /// Every removable item once. Two scans that reach the same place count it once, and an item inside another
    /// item is dropped, so the same bytes are never counted twice.
    private func items(_ facts: DeveloperFacts) -> [CleanupItem] {
        let all = allItems(facts)
        let parts = all.map { $0.location.url.standardizedFileURL.pathComponents }
        return all.indices.filter { index in
            !parts.indices.contains { other in
                other != index && parts[index].count > parts[other].count
                    && Array(parts[index].prefix(parts[other].count)) == parts[other]
            }
        }.map { all[$0] }
    }

    private func allItems(_ facts: DeveloperFacts) -> [CleanupItem] {
        var seen = Set<String>()
        var result: [CleanupItem] = []
        for cache in facts.caches where cache.bytes > 0 && seen.insert(key(cache.location)).inserted {
            result.append(
                CleanupItem(
                    findingID: Self.cacheID(cache.kind), name: cache.kind.displayName, bytes: cache.bytes,
                    risk: cache.isLink ? .careful : .safe, method: cache.isLink ? .trash : .delete,
                    location: CleanupLocation(url: cache.location)))
        }
        for build in facts.builds where build.bytes > 0 && seen.insert(key(build.location)).inserted {
            let risk = Recognition.risk(folder: build.folder, siblings: build.siblings, isLink: build.isLink)
            let safe = risk == .safe
            result.append(
                CleanupItem(
                    findingID: safe ? Self.markedID : Self.otherID, name: build.project, bytes: build.bytes,
                    risk: risk, method: safe ? .delete : .trash, location: CleanupLocation(url: build.location)))
        }
        return result
    }

    private func key(_ url: URL) -> String {
        url.standardizedFileURL.path(percentEncoded: false)
    }

    private static let markedID = "developer.build.marked"
    private static let otherID = "developer.build.other"

    private static func cacheID(_ kind: CacheKind) -> String {
        "developer.cache.\(kind.rawValue)"
    }
}
