import Foundation
import MacStethoCore

/// Remembers when each app started keeping the Mac awake, and raises a finding after the limit.
public struct SleepHoldJudge: Sendable {
    private var since: [String: Date] = [:]

    /// A judge with no holders yet.
    public init() {}

    /// Notes the holders now. A holder that left is forgotten. Findings appear after `minutes`.
    public mutating func note(_ holders: [SleepHolder], at now: Date, minutes: Int) -> [Finding] {
        let names = Set(holders.map(\.shownName))
        since = since.filter { names.contains($0.key) }
        for name in names where since[name] == nil { since[name] = now }
        let limit = Double(minutes * 60)
        return names.sorted().compactMap { name in
            guard let started = since[name], now.timeIntervalSince(started) >= limit else { return nil }
            return Finding(
                id: "battery.sleep.\(name)", area: .battery, level: .needsAttention,
                title: "\(name) is keeping the Mac awake",
                explanation: "\(name) has kept the Mac from sleeping for \(minutes) minutes.")
        }
    }
}
