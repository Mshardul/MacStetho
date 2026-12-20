import Foundation
import MacStethoCore

private struct ChargePolicy {
    var reason: String?
    var limit: Int?
    var owner: String?
    var terminated: Bool
}

/// Reads the charge limit from the system charging file. Checked by hand, never by tests. Never writes.
public struct SystemChargeLimitReader: ChargeLimitReading {
    /// A reader of this Mac.
    public init() {}

    /// The limit now. An unreadable file is unread, not unlimited.
    public func limit() async throws -> ChargeLimit {
        let url = URL(fileURLWithPath: "/Library/Preferences/com.apple.powerd.charging.plist")
        guard let data = try? Data(contentsOf: url) else { return .unread }
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) else {
            return .unread
        }
        return parse(plist)
    }

    private func parse(_ plist: Any) -> ChargeLimit {
        let policies = policies(in: plist)
        var limit: Int?
        var optimized = false
        var other = false
        for policy in policies {
            if policy.terminated { continue }
            if policy.reason == "manualChargeLimit", let value = policy.limit, value < 100 {
                limit = min(limit ?? value, value)
            } else if policy.reason?.localizedCaseInsensitiveContains("optim") == true {
                optimized = true
            } else if policy.owner != nil, policy.owner != "PowerUIAgent", policy.limit != nil {
                other = true
            }
        }
        return ChargeLimit(
            limitPercent: limit, optimizedHolding: optimized, otherAppLimiter: other, readable: true)
    }

    private func policies(in value: Any) -> [ChargePolicy] {
        if let array = value as? [Any] { return array.flatMap(policies) }
        guard let dict = value as? [String: Any] else { return [] }
        var found: [ChargePolicy] = []
        if dict["soclimit"] != nil || dict["reason"] != nil {
            found.append(
                ChargePolicy(
                    reason: dict["reason"] as? String, limit: dict["soclimit"] as? Int,
                    owner: dict["owner"] as? String, terminated: dict["terminated"] as? Bool ?? false))
        }
        return found + dict.values.flatMap(policies)
    }
}
