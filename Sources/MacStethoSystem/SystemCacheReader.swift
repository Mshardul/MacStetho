import DeveloperLeftoversCheck
import Foundation
import MacStethoCore

/// Reads the developer tool caches at fixed places under the home folder. Checked by hand, never by tests.
public struct SystemCacheReader: CacheReading {
    /// Where each tool keeps its cache, named from the home folder. One place per tool, and only ones the tool
    /// makes again by itself.
    static let places: [(kind: CacheKind, path: String)] = [
        (.xcodeBuildData, "Library/Developer/Xcode/DerivedData"),
        (.npm, ".npm/_cacache"),
        (.pnpmStore, "Library/pnpm/store"),
        (.yarn, "Library/Caches/Yarn"),
        (.pip, "Library/Caches/pip"),
        (.cocoaPods, "Library/Caches/CocoaPods"),
        (.gradle, ".gradle/caches"),
        (.homebrew, "Library/Caches/Homebrew"),
    ]

    private let home: URL

    /// A reader of the caches under `home`, the user's home folder unless told otherwise.
    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home
    }

    /// The caches that exist, each sized without going through a link. A place that does not exist is skipped,
    /// and one that cannot be read does not stop the others. Throws `ReadError.permissionDenied` only when every
    /// place that exists could not be read for lack of permission.
    @concurrent
    public func caches() async throws -> [CacheFound] {
        var found: [CacheFound] = []
        var tried = 0
        var denied = 0
        for place in Self.places {
            try Task.checkCancellation()
            switch try read(place.kind, at: home.appending(path: place.path, directoryHint: .isDirectory)) {
            case .missing: continue
            case .denied: (tried, denied) = (tried + 1, denied + 1)
            case .failed: tried += 1
            case .found(let cache): (tried, found) = (tried + 1, found + [cache])
            }
        }
        if tried > 0, denied == tried { throw ReadError.permissionDenied }
        return found
    }

    private enum Outcome {
        case missing, denied, failed
        case found(CacheFound)
    }

    /// One place. Only a cancelled read throws.
    private func read(_ kind: CacheKind, at url: URL) throws -> Outcome {
        let type: FileAttributeType?
        do {
            type = try DiskWalk.itemType(of: url)
        } catch {
            return Self.outcome(error)
        }
        switch type {
        case .typeSymbolicLink?:
            // A link is reported but never followed, so it counts nothing.
            return .found(CacheFound(kind: kind, location: url, bytes: 0, isLink: true))
        case .typeDirectory?:
            do {
                return .found(CacheFound(kind: kind, location: url, bytes: try DiskWalk.size(of: url), isLink: false))
            } catch let problem as ReadProblem {
                return Self.outcome(problem)
            }
        default:
            return .missing
        }
    }

    private static func outcome(_ problem: ReadProblem) -> Outcome {
        switch problem {
        case .missing: .missing
        case .noPermission: .denied
        // Too large to size within the budget: not offered at all, never with a total that is too small.
        case .notAFolder, .unreadable, .tooLarge: .failed
        }
    }
}
