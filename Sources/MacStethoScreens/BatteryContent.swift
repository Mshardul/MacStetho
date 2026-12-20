import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings

/// Builds the Battery page from the last checkup and the live lists.
struct CheckState {
    var checked: Bool
    var failed: Bool
}

struct BatteryPageInput {
    var run: CheckupRun?
    var keeper: BatteryKeeper
    var sleepFindings: [Finding]
    var limits: BatteryLimits
    var history: [HistoryPoint]
    var historyLimits: HistoryLimits
    var now: Date
    var hidden: Set<String>
}

@MainActor
enum BatteryContent {
    static func page(_ input: BatteryPageInput) -> BatteryPageContent {
        let run = input.run
        let keeper = input.keeper
        let sleepFindings = input.sleepFindings
        let limits = input.limits
        let history = input.history
        let historyLimits = input.historyLimits
        let now = input.now
        let hidden = input.hidden
        let health = run?.result(for: "battery")
        let facts = facts(from: health)
        let findings = shownFindings(health, sleep: sleepFindings, hidden: hidden)
        let checked = health.map { if case .checked = $0.outcome { true } else { false } } ?? false
        let failed = healthFailed(health) != nil
        return BatteryPageContent(
            state: .ready, title: title(facts: facts, findings: findings, checked: checked, failed: failed),
            subtitle: subtitle(facts, failed: failed),
            tiles: tiles(input, facts: facts, state: CheckState(checked: checked, failed: failed), findings: findings),
            capacityGraph: TrendGraph.batteryCapacity(points: history, limits: historyLimits),
            chargeGraph: TrendGraph.batteryChargeToday(points: history, limits: historyLimits, now: now),
            showGraphs: facts?.health.hasBattery != false && checked, showingCharge: keeper.showingCharge,
            energy: energyRows(keeper), energyNotice: energyNotice(keeper), sleep: sleepFacts(keeper),
            sleepEmpty: sleepEmpty(keeper), devices: deviceFacts(keeper, limits: limits),
            devicesEmpty: devicesEmpty(keeper),
            advice: advice(facts: facts, findings: findings, keeper: keeper, failed: failed),
            selected: keeper.picked, detail: detail(keeper), healthFailed: healthFailed(health),
            mood: findings.isEmpty && checked ? .content : (failed || !findings.isEmpty ? .worried : .content),
            needsCheck: !checked)
    }

    private static func facts(from result: CheckResult?) -> BatteryFacts? {
        guard let result, case .checked = result.outcome else { return nil }
        let readings = result.readings
        func value(_ name: String) -> Double? { readings.first { $0.name == name }?.value }
        let hasBattery = (value("hasBattery") ?? 1) != 0
        let power: BatteryPower? =
            value("onBattery").map { $0 == 0 ? .adapter : .battery }
        let health = BatteryHealth(
            hasBattery: hasBattery, chargePercent: value("chargePercent"), power: power,
            capacityPercent: value("capacityPercent"), cycleCount: value("cycleCount").map(Int.init))
        let limit = ChargeLimit(
            limitPercent: value("limitPercent").map(Int.init),
            optimizedHolding: (value("optimizedHolding") ?? 0) != 0,
            otherAppLimiter: (value("otherAppLimiter") ?? 0) != 0,
            readable: (value("limitReadable") ?? 0) != 0)
        return BatteryFacts(health: health, limit: limit)
    }

    private static func shownFindings(_ result: CheckResult?, sleep: [Finding], hidden: Set<String>) -> [Finding] {
        var list: [Finding] = []
        if case .checked(let findings) = result?.outcome { list += findings }
        list += sleep
        return list.filter { !hidden.contains($0.id) }
    }

    private static func title(facts: BatteryFacts?, findings: [Finding], checked: Bool, failed: Bool) -> String {
        if failed { return "Battery: could not check" }
        if !checked { return "Battery" }
        if facts?.health.hasBattery == false { return "Battery: no built-in battery" }
        if findings.contains(where: { $0.id == "battery.failure" || $0.id == "battery.worn" }) {
            return "Battery: service recommended"
        }
        return "Battery: healthy"
    }

    private static func subtitle(_ facts: BatteryFacts?, failed: Bool) -> String {
        if failed { return "Nothing was changed." }
        guard let facts else { return "Not checked yet." }
        if !facts.health.hasBattery { return "This Mac has no battery." }
        let charge = facts.health.chargePercent.map { "\(Int($0))% charged" } ?? "charge not shown"
        let source =
            facts.health.power == .battery
            ? "On battery" : facts.health.power == .adapter ? "On the adapter" : "Power source not shown"
        return "\(source), \(charge)."
    }

    private static func tiles(
        _ input: BatteryPageInput, facts: BatteryFacts?, state: CheckState,
        findings: [Finding]
    ) -> [BatteryPageContent.Tile] {
        let limits = input.limits
        let checked = state.checked
        let failed = state.failed
        if failed {
            return [
                .init(label: "Capacity", value: "Could not check", note: "of when new"),
                .init(label: "Charge cycles", value: "Could not check", note: "so far"),
                .init(label: "Charge limit", value: "Could not check", note: ""),
            ]
        }
        guard checked else {
            return [
                .init(label: "Capacity", value: "—", note: "Run a checkup"),
                .init(label: "Charge cycles", value: "—", note: "Run a checkup"),
                .init(label: "Charge limit", value: "—", note: "Run a checkup"),
            ]
        }
        guard let facts, facts.health.hasBattery else { return [] }
        let worn =
            findings.contains { $0.id == "battery.worn" || $0.id == "battery.failure" }
            || (facts.health.capacityPercent ?? 100) < Double(limits.capacityAttentionPercent)
        return [
            .init(
                label: "Capacity", value: facts.health.capacityPercent.map { "\(Int($0))%" } ?? "Could not check",
                note: "of when new", tone: worn ? .bad : .normal),
            .init(
                label: "Charge cycles", value: facts.health.cycleCount.map(String.init) ?? "Could not check",
                note: "so far"),
            limitTile(facts.limit),
        ]
    }

    private static func limitTile(_ limit: ChargeLimit) -> BatteryPageContent.Tile {
        if !limit.readable {
            return .init(label: "Charge limit", value: "Could not check", note: "")
        }
        if let percent = limit.limitPercent {
            return .init(label: "Charge limit", value: "\(percent)%", note: "set in macOS")
        }
        if limit.optimizedHolding {
            return .init(label: "Charge limit", value: "Held", note: "Held by Optimized Battery Charging")
        }
        return .init(label: "Charge limit", value: "none set", note: "")
    }

    private static func energyRows(_ keeper: BatteryKeeper) -> [BatteryPageContent.EnergyRow] {
        let holders = Set(keeper.sleep.map(\.shownName))
        return keeper.energy.map { row in
            guard holders.contains(row.name) else { return row }
            return BatteryPageContent.EnergyRow(
                id: row.id, name: row.name, note: "keeping the Mac awake now", rank: row.rank,
                percent: row.percent, tone: .warning)
        }
    }

    private static func energyNotice(_ keeper: BatteryKeeper) -> String? {
        if keeper.energyFailed { return "I could not read which apps are using energy. Try again." }
        if keeper.unreadEnergy > 0 { return "\(keeper.unreadEnergy) apps I could not read." }
        return nil
    }

    private static func advice(
        facts: BatteryFacts?, findings: [Finding], keeper: BatteryKeeper, failed: Bool
    ) -> ResourcePageContent.Advice {
        if failed {
            return ResourcePageContent.Advice(
                title: "I could not check the battery", text: "Try again. Nothing was changed.")
        }
        if let finding = findings.first {
            return ResourcePageContent.Advice(title: finding.title, text: finding.explanation)
        }
        if facts == nil {
            return ResourcePageContent.Advice(
                title: "I have not checked the battery yet",
                text: "Run a checkup and I will tell you how healthy it is.")
        }
        if facts?.health.hasBattery == false {
            return ResourcePageContent.Advice(
                title: "This Mac has no battery",
                text: "I can still see what is using energy, what is keeping it awake, and Bluetooth devices.")
        }
        if let holder = keeper.sleep.first {
            return ResourcePageContent.Advice(
                title: "Battery is fine",
                text: "\(holder.shownName) is keeping your Mac from sleeping right now.")
        }
        return ResourcePageContent.Advice(title: "Battery is fine", text: "Nothing needs attention.")
    }

    private static func healthFailed(_ result: CheckResult?) -> String? {
        guard case .couldNotCheck = result?.outcome else { return nil }
        return "Nothing was changed."
    }
}
