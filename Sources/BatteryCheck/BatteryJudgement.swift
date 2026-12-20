import Foundation
import MacStethoCore
import MacStethoSettings

/// Turns battery facts into findings, readings and a report line.
enum BatteryJudgement {
    static func findings(_ facts: BatteryFacts, limits: BatteryLimits) -> [Finding] {
        guard facts.health.hasBattery else { return [] }
        var found: [Finding] = []
        if facts.health.condition == .permanentFailure {
            found.append(failure(facts.health))
        } else if worn(facts.health, limits: limits) {
            found.append(wornFinding(facts.health))
        }
        if facts.limit.readable, facts.limit.limitPercent != nil, facts.limit.otherAppLimiter {
            found.append(twoLimiters())
        }
        return found
    }

    static func readings(_ facts: BatteryFacts) -> [Metric] {
        healthReadings(facts.health) + limitReadings(facts.limit)
    }

    private static func healthReadings(_ health: BatteryHealth) -> [Metric] {
        var list = [Metric(name: "hasBattery", value: health.hasBattery ? 1 : 0, unit: .count)]
        if let charge = health.chargePercent {
            list.append(Metric(name: "chargePercent", value: charge, unit: .percent))
        }
        if let power = health.power {
            list.append(Metric(name: "onBattery", value: power == .battery ? 1 : 0, unit: .count))
        }
        if let capacity = health.capacityPercent {
            list.append(Metric(name: "capacityPercent", value: capacity, unit: .percent))
        }
        if let cycles = health.cycleCount {
            list.append(Metric(name: "cycleCount", value: Double(cycles), unit: .count))
        }
        return list
    }

    private static func limitReadings(_ limit: ChargeLimit) -> [Metric] {
        guard limit.readable else { return [] }
        var list = [Metric(name: "limitReadable", value: 1, unit: .count)]
        if let value = limit.limitPercent {
            list.append(Metric(name: "limitPercent", value: Double(value), unit: .percent))
        }
        if limit.optimizedHolding { list.append(Metric(name: "optimizedHolding", value: 1, unit: .count)) }
        if limit.otherAppLimiter { list.append(Metric(name: "otherAppLimiter", value: 1, unit: .count)) }
        return list
    }

    static func reportLines(_ facts: BatteryFacts) -> [ReportLine] {
        guard facts.health.hasBattery else {
            return [ReportLine(label: "Battery", parts: [.words("no battery")])]
        }
        var parts: [ReportLine.Part] = []
        if let capacity = facts.health.capacityPercent {
            parts += [.percent(capacity), .words("capacity")]
        }
        if let cycles = facts.health.cycleCount {
            if !parts.isEmpty { parts.append(.words(",")) }
            parts += [.count(cycles), .words("cycles")]
        }
        if let charge = facts.health.chargePercent {
            if !parts.isEmpty { parts.append(.words(",")) }
            parts += [.percent(charge), .words("charged")]
        }
        if parts.isEmpty { parts = [.words("could not be read")] }
        return [ReportLine(label: "Battery", parts: parts)]
    }

    private static func worn(_ health: BatteryHealth, limits: BatteryLimits) -> Bool {
        if let capacity = health.capacityPercent, capacity < Double(limits.capacityAttentionPercent) {
            return true
        }
        if health.condition == .checkBattery { return true }
        if health.health == .fair || health.health == .poor { return true }
        return false
    }

    private static func wornFinding(_ health: BatteryHealth) -> Finding {
        let held = health.capacityPercent.map { "It holds \(Int($0))% of what it did when new." }
        let text = [held, "A repair shop can replace a battery."].compactMap { $0 }.joined(separator: " ")
        return Finding(
            id: "battery.worn", area: .battery, level: .needsAttention, title: "The battery is worn",
            explanation: text)
    }

    private static func failure(_ health: BatteryHealth) -> Finding {
        Finding(
            id: "battery.failure", area: .battery, level: .serious, title: "The battery has failed",
            explanation: "macOS reports a permanent battery failure. A repair shop can replace it.")
    }

    private static func twoLimiters() -> Finding {
        Finding(
            id: "battery.twoLimiters", area: .battery, level: .needsAttention, title: "Two charge limiters",
            explanation: "macOS and another app are both limiting the charge. They can fight. Keep one.")
    }
}
