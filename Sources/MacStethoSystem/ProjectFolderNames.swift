import Foundation

/// Turns the saved project folder names into places under the home folder. This is the trust boundary: the
/// names come from a file the user can edit by hand, so anything that could lead outside the home folder is
/// dropped, never repaired.
public enum ProjectFolderNames {
    /// The places for `names`, named from `home`, with links in the path resolved. Dropped: empty or blank
    /// names, absolute paths, names starting with `~`, names with a `..` part or a control character, places not
    /// strictly under the home folder, and places whose links lead outside it. Each place appears once.
    public static func resolve(_ names: [String], home: URL) -> [URL] {
        resolve(names, home: home) { $0.resolvingSymlinksInPath() }
    }

    /// As `resolve(_:home:)`, with the link resolution given, so the rules can be checked without a disk.
    static func resolve(_ names: [String], home: URL, resolvingLinks: (URL) -> URL) -> [URL] {
        let homeParts = home.standardizedFileURL.pathComponents
        let realHomeParts = resolvingLinks(home.standardizedFileURL).standardizedFileURL.pathComponents
        guard PathRules.isDeepEnough(homeParts) else { return [] }
        var seen = Set<String>()
        var result: [URL] = []
        for name in names {
            guard let place = place(name, home: home), PathRules.isStrictlyInside(place.pathComponents, homeParts)
            else { continue }
            let real = resolvingLinks(place).standardizedFileURL
            guard PathRules.isStrictlyInside(real.pathComponents, realHomeParts),
                seen.insert(real.path(percentEncoded: false)).inserted
            else { continue }
            result.append(real)
        }
        return result
    }

    /// The place a name means, or nil if the name is refused before it is joined to the home folder.
    static func place(_ name: String, home: URL) -> URL? {
        guard !name.allSatisfy(\.isWhitespace), !name.hasPrefix("/"), !name.hasPrefix("~"),
            !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
        else { return nil }
        let parts = name.split(separator: "/", omittingEmptySubsequences: true)
        guard !parts.isEmpty, !parts.contains("..") else { return nil }
        return home.appending(path: name, directoryHint: .isDirectory).standardizedFileURL
    }
}

/// Pure rules about paths, shared by the name resolution and the remover's guard.
enum PathRules {
    /// The fewest parts below `/` a place may have before anything inside it is touched, as in `/Users/name`.
    static let shallowestHome = 2

    /// Whether `child` is inside `parent` and not `parent` itself, by whole path parts.
    static func isStrictlyInside(_ child: [String], _ parent: [String]) -> Bool {
        child.count > parent.count && Array(child.prefix(parent.count)) == parent
    }

    /// Whether `child` is `parent` or inside it, by whole path parts.
    static func isInsideOrSame(_ child: [String], _ parent: [String]) -> Bool {
        child == parent || isStrictlyInside(child, parent)
    }

    /// Whether a home folder's parts are at least `/Users/name` deep, so nothing near `/` is ever in reach.
    static func isDeepEnough(_ parts: [String]) -> Bool {
        parts.first == "/" && parts.count - 1 >= shallowestHome && !parts.contains("..")
    }
}
