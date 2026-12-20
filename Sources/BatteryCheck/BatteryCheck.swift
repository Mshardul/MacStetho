import Foundation
import MacStethoCore
import MacStethoSettings

/// Warns when the battery is worn, failed, or two charge limiters are fighting.
public struct BatteryCheck: Check {
    private let healthReader: any BatteryHealthReading
    private let limitReader: any ChargeLimitReading
    private let limits: BatteryLimits

    /// Stable identity of the check.
    public let id = "battery"
    /// The part of the Mac it looks at.
    public let area = Area.battery
    /// What the shareable report calls the check.
    public let name: StaticString = "battery"

    /// A check that reads through the two readers and judges by `limits`.
    public init(health: any BatteryHealthReading, limit: any ChargeLimitReading, limits: BatteryLimits) {
        healthReader = health
        limitReader = limit
        self.limits = limits
    }

    /// Reads health, then the charge limit. A failed limit read does not fail health.
    public func collect() async throws -> BatteryFacts {
        guard limits.isValid else { throw ReadError.unavailable }
        let health = try await healthReader.health()
        if health.hasBattery, health.capacityPercent == nil, health.condition == nil {
            throw ReadError.unavailable
        }
        let limit: ChargeLimit
        do {
            limit = try await limitReader.limit()
        } catch {
            limit = .unread
        }
        return BatteryFacts(health: health, limit: limit)
    }

    /// Findings from the facts. Sleep holds are judged by the collector, not here.
    public func judge(_ facts: BatteryFacts) -> [Finding] {
        BatteryJudgement.findings(facts, limits: limits)
    }

    /// Numbers behind the facts.
    public func readings(_ facts: BatteryFacts) -> [Metric] {
        BatteryJudgement.readings(facts)
    }

    /// The shareable line: numbers and categories only.
    public func reportLines(_ facts: BatteryFacts) -> [ReportLine] {
        BatteryJudgement.reportLines(facts)
    }
}
