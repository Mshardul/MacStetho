import Foundation

/// One thing inside a folder, read without following links.
struct FolderEntry: Equatable, Sendable {
    /// Its name only.
    let name: String
    /// Where it is.
    let url: URL
    /// A real folder. A link to a folder is never one.
    let isFolder: Bool
    /// A link to somewhere else.
    let isLink: Bool
    /// The space removing a regular file frees, and 0 for anything else.
    let bytes: Int64
    /// The file's identity on its volume, when known, so a file is counted once.
    var identity: UInt64?
}

/// Why a place could not be read. Fixed reasons, never a path.
enum ReadProblem: Error, Equatable {
    /// Nothing is there.
    case missing
    /// It is there but is not a real folder: a file, or a link.
    case notAFolder
    /// The Mac would not let the app read it.
    case noPermission
    /// It could not be read for another reason.
    case unreadable
    /// It holds too many entries to size within the budget.
    case tooLarge
}

/// Reads folders on the real disk without ever following a link. Checked by hand, never by tests.
enum DiskWalk {
    /// At most this many entries are read to size one item. Past it the item is not offered at all, so it is
    /// never shown with a total that is too small.
    static let sizeBudget = 2_000_000

    private static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isSymbolicLinkKey, .isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey,
        .linkCountKey, .mayShareFileContentKey, .fileIdentifierKey,
    ]

    /// The type of the item itself: a link's own type, never that of what it points to.
    static func itemType(of url: URL) throws(ReadProblem) -> FileAttributeType? {
        do {
            let attributes = try FileManager().attributesOfItem(atPath: url.path(percentEncoded: false))
            return attributes[.type] as? FileAttributeType
        } catch {
            throw problem(error)
        }
    }

    /// What is inside a real folder. A link, even one to a folder, is refused and never opened.
    static func entries(in url: URL) throws(ReadProblem) -> [FolderEntry] {
        guard try itemType(of: url) == .typeDirectory else { throw .notAFolder }
        let children: [URL]
        do {
            children = try FileManager().contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: [])
        } catch {
            throw problem(error)
        }
        return children.map { child in
            let values = try? child.resourceValues(forKeys: Set(keys))
            let isLink = values?.isSymbolicLink ?? true
            return FolderEntry(
                name: child.lastPathComponent, url: child, isFolder: !isLink && values?.isDirectory == true,
                isLink: isLink, bytes: isLink ? 0 : freedBytes(values), identity: values?.fileIdentifier)
        }
    }

    /// The space removing a file really frees. A file with another hard link, or whose content may be shared
    /// with a clone, counts nothing, because removing it may free nothing: the size is never overstated.
    private static func freedBytes(_ values: URLResourceValues?) -> Int64 {
        guard let values, values.isRegularFile == true, values.linkCount == 1, values.mayShareFileContent != true
        else { return 0 }
        return Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
    }

    /// The space the regular files inside a real folder take, without going through any link, each file once.
    /// A folder inside that cannot be read counts nothing, so the size is never overstated. Throws
    /// `ReadProblem.tooLarge` once more than `budget` entries have been read, so the item is not offered.
    static func size(
        of url: URL, budget: Int = sizeBudget, list: (URL) throws -> [FolderEntry] = { try entries(in: $0) }
    ) throws -> Int64 {
        var total: Int64 = 0
        var left = budget
        var counted = Set<UInt64>()
        var waiting = [url]
        var first = true
        while let folder = waiting.popLast() {
            try Task.checkCancellation()
            let found: [FolderEntry]
            do {
                found = try list(folder)
            } catch {
                if first { throw error }
                continue
            }
            first = false
            left -= found.count
            guard left >= 0 else { throw ReadProblem.tooLarge }
            for entry in found {
                if entry.isFolder { waiting.append(entry.url) }
                guard entry.bytes > 0, entry.identity.map({ counted.insert($0).inserted }) ?? true else { continue }
                total += entry.bytes
            }
        }
        return total
    }

    private static func problem(_ error: any Error) -> ReadProblem {
        switch (error as? CocoaError)?.code {
        case .fileNoSuchFile?, .fileReadNoSuchFile?: .missing
        case .fileReadNoPermission?: .noPermission
        default: .unreadable
        }
    }
}
