import CryptoKit
import Foundation
import MacStethoHistory
import Security

/// A key kept in the Keychain for this app, on this Mac only, available after the first unlock. The history's
/// key unless another service and account are given, such as the activity log's.
///
/// Anything but "found" and "not there" is read as "not available now", so a Keychain that is only locked
/// never makes the app give up a good history.
public struct KeychainKey: KeyProviding {
    private let service: String
    private let account: String

    /// The key kept under this service and account. The defaults are the history's, so its key keeps working.
    public init(service: String = "MacStetho history key", account: String = "history") {
        self.service = service
        self.account = account
    }

    /// The activity log's own key, apart from the history's.
    public static let activity = KeychainKey(service: "MacStetho activity key", account: "activity")

    /// The saved key, or `nil` if there is none.
    public func existingKey() async throws -> SymmetricKey? {
        var search = query()
        search[kSecReturnData as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary, &found)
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
        var item = query()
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

    private func query() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
