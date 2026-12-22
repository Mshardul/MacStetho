import CryptoKit
import Foundation

/// How an item leaves the disk.
public enum RemovalMethod: String, Codable, Sendable {
    case delete, trash
}

/// Where an item is. It never prints its path, so a path cannot get into a string by accident.
public struct CleanupLocation: Equatable, Sendable, CustomStringConvertible {
    /// The place on disk. Only the code that removes the item reads it.
    public let url: URL

    /// A place on disk.
    public init(url: URL) {
        self.url = url
    }

    /// Always "hidden".
    public var description: String { "hidden" }
}

/// One thing a cleanup can remove. Never saved, never shown with its path.
public struct CleanupItem: Equatable, Identifiable, Sendable {
    /// Stable, and derived from the location by hashing, never the path itself.
    public let id: String
    /// The finding it belongs to.
    public let findingID: String
    /// What the user sees, such as a project folder's name.
    public let name: String
    /// How much space it holds.
    public let bytes: Int64
    /// How much removing it can cost.
    public let risk: Risk
    /// Whether it is deleted or moved to the Trash.
    public let method: RemovalMethod
    /// Where it is.
    public let location: CleanupLocation

    /// An item with its id taken from its location.
    public init(
        findingID: String, name: String, bytes: Int64, risk: Risk, method: RemovalMethod,
        location: CleanupLocation
    ) {
        let digest = SHA256.hash(data: Data(location.url.path(percentEncoded: false).utf8))
        self.id = digest.prefix(8).map { String(format: "%02x", $0) }.joined()
        self.findingID = findingID
        self.name = name
        self.bytes = bytes
        self.risk = risk
        self.method = method
        self.location = location
    }
}
