import BatteryCheck
import Foundation
import MacStethoCore
import MacStethoSettings
import Testing

private struct FakeHealth: BatteryHealthReading {
    var value: BatteryHealth
    var error: ReadError?
    func health() async throws -> BatteryHealth {
        if let error { throw error }
        return value
    }
}

private struct FakeLimit: ChargeLimitReading {
    var value: ChargeLimit
    var fails = false
    func limit() async throws -> ChargeLimit {
        if fails { throw ReadError.unavailable }
        return value
    }
}

private func check(
    _ health: BatteryHealth,
    limit: ChargeLimit = ChargeLimit(
        limitPercent: nil, optimizedHolding: false, otherAppLimiter: false, readable: true),
    limitFails: Bool = false
) -> BatteryCheck {
    BatteryCheck(
        health: FakeHealth(value: health), limit: FakeLimit(value: limit, fails: limitFails),
        limits: .default)
}

private let healthy = BatteryHealth(
    hasBattery: true, chargePercent: 64, power: .battery, isCharging: false, capacityPercent: 88, cycleCount: 214,
    health: .good, condition: .good)

@Test func healthyBatteryHasNoFinding() async {
    let result = await check(healthy).run()
    #expect(result.outcome == .checked([]))
    #expect(result.readings.contains { $0.name == "capacityPercent" && $0.value == 88 })
    #expect(result.report.map { "\($0.label)" } == ["Battery"])
}

@Test func capacityUnderEightyIsWorn() async {
    let worn = BatteryHealth(
        hasBattery: true, chargePercent: 64, capacityPercent: 79, cycleCount: 900, condition: .good)
    let result = await check(worn).run()
    guard case .checked(let findings) = result.outcome else {
        Issue.record("expected findings")
        return
    }
    #expect(findings.map(\.id) == ["battery.worn"])
    #expect(findings[0].level == .needsAttention)
}

@Test func checkBatteryConditionIsWorn() async {
    let health = BatteryHealth(hasBattery: true, capacityPercent: 88, condition: .checkBattery)
    let result = await check(health).run()
    guard case .checked(let findings) = result.outcome else {
        Issue.record("expected findings")
        return
    }
    #expect(findings.map(\.id) == ["battery.worn"])
}

@Test func permanentFailureIsSerious() async {
    let health = BatteryHealth(hasBattery: true, capacityPercent: 70, condition: .permanentFailure)
    let result = await check(health).run()
    guard case .checked(let findings) = result.outcome else {
        Issue.record("expected findings")
        return
    }
    #expect(findings.map(\.id) == ["battery.failure"])
    #expect(findings[0].level == .serious)
}

@Test func noBatteryIsCheckedWithNoFinding() async {
    let result = await check(.none).run()
    #expect(result.outcome == .checked([]))
    #expect(result.readings.contains { $0.name == "hasBattery" && $0.value == 0 })
}

@Test func missingConditionWithGoodCapacityIsNotWorn() async {
    let health = BatteryHealth(hasBattery: true, capacityPercent: 88, condition: nil)
    let result = await check(health).run()
    #expect(result.outcome == .checked([]))
}

@Test func missingConditionAndCapacityCannotBeChecked() async {
    let health = BatteryHealth(hasBattery: true, chargePercent: 64, condition: nil)
    let result = await check(health).run()
    #expect(result.outcome == .couldNotCheck(.unavailable))
}

@Test func percentMaxCapacityIsNotHealth() {
    #expect(BatteryCapacity.percent(design: 8694, full: 7048) == 81)
    #expect(BatteryCapacity.percent(design: 100, full: 100) == nil)
    #expect(BatteryCapacity.percent(design: nil, full: 7048) == nil)
}

@Test func oneNumericLimitRaisesNoTwoLimiterFinding() async {
    let limit = ChargeLimit(limitPercent: 80, optimizedHolding: false, otherAppLimiter: false, readable: true)
    let result = await check(healthy, limit: limit).run()
    #expect(result.outcome == .checked([]))
}

@Test func optimizedHoldAloneIsNotTwoLimiters() async {
    let limit = ChargeLimit(limitPercent: nil, optimizedHolding: true, otherAppLimiter: false, readable: true)
    let result = await check(healthy, limit: limit).run()
    #expect(result.outcome == .checked([]))
}

@Test func numericLimitPlusAnotherAppIsTwoLimiters() async {
    let limit = ChargeLimit(limitPercent: 80, optimizedHolding: false, otherAppLimiter: true, readable: true)
    let result = await check(healthy, limit: limit).run()
    guard case .checked(let findings) = result.outcome else {
        Issue.record("expected findings")
        return
    }
    #expect(findings.map(\.id) == ["battery.twoLimiters"])
}

@Test func unreadLimitDoesNotFailHealth() async {
    let result = await check(healthy, limitFails: true).run()
    #expect(result.outcome == .checked([]))
}

@Test func cycleCountNeverRaisesAFinding() async {
    let health = BatteryHealth(
        hasBattery: true, capacityPercent: 88, cycleCount: 2000, health: .good, condition: .good)
    let result = await check(health).run()
    #expect(result.outcome == .checked([]))
}
