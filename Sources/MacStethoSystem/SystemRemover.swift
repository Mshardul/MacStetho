import Foundation
import MacStethoCore
import MacStethoTreatment

/// Why a removal failed. A fixed reason, never a path or error text.
public enum RemovalFailure: Error, Equatable, Sendable {
    /// What is at the place could not be read, so it was left alone.
    case unreadable
    /// The Mac would not remove it.
    case notRemoved
}

/// Removes one item from the real disk. Checked by hand, never run against the real home folder by tests.
///
/// Before anything is touched, `RemovalGuard` refuses any place that is not strictly inside the home folder,
/// including one whose folder leads outside it through a link. A link is removed as a link: it is never resolved,
/// and what it points to is never touched.
public struct SystemRemover: Removing {
    private let home: URL

    /// A remover that only removes inside `home`, the user's home folder unless told otherwise.
    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home
    }

    /// Deletes or moves to the Trash. A place that is no longer there is `.alreadyGone`. Throws a
    /// `RemovalRefusal` for a place the guard refuses and a `RemovalFailure` when the Mac will not remove it.
    @concurrent
    public func remove(_ location: CleanupLocation, how: RemovalMethod) async throws -> RemovalOutcome {
        let url = location.url
        // Known limit: between resolving the folder below and removing, another process of the same user could
        // swap a folder for a link. Only a process that can already change these files could do it.
        try RemovalGuard.check(url, home: home)
        try RemovalGuard.checkReal(
            parent: url.deletingLastPathComponent().resolvingSymlinksInPath(), home: home.resolvingSymlinksInPath())
        let manager = FileManager()
        let type: FileAttributeType?
        do {
            // The attributes of the item itself: a link's own, never those of what it points to.
            type = try manager.attributesOfItem(atPath: url.path(percentEncoded: false))[.type] as? FileAttributeType
        } catch let error as CocoaError where Self.isGone(error) {
            return .alreadyGone
        } catch {
            throw RemovalFailure.unreadable
        }
        do {
            // `removeItem` removes a link itself and never what it points to. Moving a link to the Trash is not
            // documented to leave its target alone, so a link is always removed with `removeItem`. A link holds
            // no data of its own, so nothing is lost.
            if type == .typeSymbolicLink || how == .delete {
                try manager.removeItem(at: url)
            } else {
                try manager.trashItem(at: url, resultingItemURL: nil)
            }
        } catch let error as CocoaError where Self.isGone(error) {
            return .alreadyGone
        } catch {
            throw RemovalFailure.notRemoved
        }
        return .removed
    }

    private static func isGone(_ error: CocoaError) -> Bool {
        error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile
    }
}
