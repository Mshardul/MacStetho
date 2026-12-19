import CryptoKit
import Foundation
import MacStethoHistory
import Security

/// The history's key, kept in the Keychain for this app, on this Mac only, available after the first unlock.
///
/// Anything but "found" and "not there" is read as "not available now", so a Keychain that is only locked
/// never makes the app give up a good history.
public struct KeychainKey: KeyProviding {
    private static let service = "MacStetho history key"
    private static let account = "history"

    /// The key of this app.
    public init() {}

    /// The saved key, or `nil` if there is none.
    public func existingKey() async throws -> SymmetricKey? {
        var query = Self.query()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        switch status {
        case errSecSuccess:
            guard let data = found as? Data, data.count == 32 else { throw HistoryError.notAvailableNow }
            return SymmetricKey(data: data)
        case errSecItemNotFound:
            return nil
        default:
            throw HistoryError.notAvailableNow
        }
    }

    /// Makes a new key and keeps it. If another one was saved meanwhile, that one is used.
    public func createKey() async throws -> SymmetricKey {
        let key = SymmetricKey(size: .bits256)
        var item = Self.query()
        item[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        switch SecItemAdd(item as CFDictionary, nil) {
        case errSecSuccess:
            return key
        case errSecDuplicateItem:
            if let saved = try await existingKey() { return saved }
            throw HistoryError.notAvailableNow
        default:
            throw HistoryError.notAvailableNow
        }
    }

    private static func query() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
