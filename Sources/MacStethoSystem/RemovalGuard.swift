import Foundation

/// Why the remover refused a place. A fixed reason, never a path.
public enum RemovalRefusal: Error, Equatable, Sendable {
    /// The place is not a file on this Mac.
    case notAFile
    /// The place has a `..` part.
    case climbsUp
    /// The place is `/` or too near it, or the home folder itself is too near `/`.
    case tooHigh
    /// The place is the home folder itself.
    case homeItself
    /// The place is not inside the home folder.
    case outsideHome
    /// The folder holding the place leads outside the home folder through a link.
    case leadsOutsideHome
}

/// The last check before anything is removed, kept apart from the disk so it can be checked with made-up places.
enum RemovalGuard {
    /// The fewest parts below `/` a removable place has, as in `/Users/name/thing`.
    static let shallowestPlace = 3

    /// Refuses a place that is not strictly inside the home folder as given, before anything on disk is read.
    static func check(_ location: URL, home: URL) throws(RemovalRefusal) {
        guard location.isFileURL, home.isFileURL else { throw .notAFile }
        let rawParts = location.path(percentEncoded: false).split(separator: "/")
        let rawHomeParts = home.path(percentEncoded: false).split(separator: "/")
        guard !rawParts.contains(".."), !rawHomeParts.contains("..") else { throw .climbsUp }
        let parts = location.standardizedFileURL.pathComponents
        let homeParts = home.standardizedFileURL.pathComponents
        guard PathRules.isDeepEnough(homeParts) else { throw .tooHigh }
        guard parts != homeParts else { throw .homeItself }
        guard parts.first == "/", parts.count - 1 >= shallowestPlace else { throw .tooHigh }
        guard PathRules.isStrictlyInside(parts, homeParts) else { throw .outsideHome }
    }

    /// Refuses a place whose folder, with its links resolved, is not the home folder or inside it.
    static func checkReal(parent: URL, home: URL) throws(RemovalRefusal) {
        let parentParts = parent.standardizedFileURL.pathComponents
        let homeParts = home.standardizedFileURL.pathComponents
        guard PathRules.isDeepEnough(homeParts) else { throw .tooHigh }
        guard PathRules.isInsideOrSame(parentParts, homeParts) else { throw .leadsOutsideHome }
    }
}
