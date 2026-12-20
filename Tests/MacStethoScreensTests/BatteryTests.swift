import BatteryCheck
import Foundation
import MacStethoCore
import MacStethoSettings
import Testing

@testable import MacStethoScreens

private struct FakeHealth: BatteryHealthReading {
    var value: BatteryHealth
    var fails = false
    func health() async throws -> BatteryHealth {
        if fails { throw ReadError.unavailable }
        return value
    }
}

private struct FakeLimit: ChargeLimitReading {
    var value: ChargeLimit
    func limit() async throws -> ChargeLimit { value }
}

private actor EnergyBox {
    var samples: [EnergySample]
    var index = 0
    init(_ samples: [EnergySample]) { self.samples = samples }
    func next() -> EnergySample {
        defer { index += 1 }
        guard !samples.isEmpty else {
            return EnergySample(processes: [], takenAt: Date(timeIntervalSince1970: 0))
        }
        return samples[min(index, samples.count - 1)]
    }
}

private struct BoxedEnergy: EnergyRankingReading {
    let box: EnergyBox
    func sample() async throws -> EnergySample { await box.next() }
}

private struct FakeSleep: SleepHoldingReading {
    var holders: [SleepHolder]
    func holders() async throws -> [SleepHolder] { holders }
}

private struct FakeBluetooth: BluetoothBatteryReading {
    var devices: [BluetoothDevice]
    func devices() async throws -> [BluetoothDevice] { devices }
}

private let healthy = BatteryHealth(
    hasBattery: true, chargePercent: 64, power: .battery, capacityPercent: 88, cycleCount: 214, condition: .good)

@MainActor
private func batteryModel(
    health: BatteryHealth = healthy,
    limit: ChargeLimit = ChargeLimit(
        limitPercent: 80, optimizedHolding: false, otherAppLimiter: false, readable: true),
    energy: [EnergySample] = [],
    sleep: [SleepHolder] = [],
    devices: [BluetoothDevice] = [], healthFails: Bool = false
) -> ScanModel {
    let check = BatteryCheck(
        health: FakeHealth(value: health, fails: healthFails), limit: FakeLimit(value: limit), limits: .default)
    return ScanModel(
        settings: { _ in LoadedSettings(settings: .default, problems: []) },
        checks: { _ in [FakeDisk(), check] },
        machine: FakeMachine(), ignored: FakeStore(), preferences: FakePreferences(),
        energy: BoxedEnergy(box: EnergyBox(energy)), sleep: FakeSleep(holders: sleep),
        bluetooth: FakeBluetooth(devices: devices), minimumCheckingTime: .zero,
        now: { Date(timeIntervalSince1970: 1_800_000_000) })
}

@MainActor
@Test func healthyBatteryUpdatesHomeAndReport() async {
    let model = batteryModel()
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    #expect(model.content().page == .scan)
    guard case .home(let home) = model.content().phase else {
        Issue.record("expected home")
        return
    }
    #expect(home.parts.last { $0.area == .battery }?.value.contains("88") == true)
    model.send(.select(.battery))
    await model.waitForBattery()
    #expect(model.content().battery.title == "Battery: healthy")
    #expect(model.content().report?.contains("88%") == true)
    #expect(model.content().report?.contains("Video") != true)
}

@MainActor
@Test func liveListsShowBeforeACheckup() async {
    let first = EnergySample(
        processes: [EnergyProcess(name: "Browser", ownerName: "Browser", energyNanojoules: 10)],
        takenAt: Date(timeIntervalSince1970: 0))
    let second = EnergySample(
        processes: [EnergyProcess(name: "Browser", ownerName: "Browser", energyNanojoules: 40)],
        takenAt: Date(timeIntervalSince1970: 1))
    let model = batteryModel(
        energy: [first, second],
        sleep: [
            SleepHolder(name: "VideoCall", ownerName: "Video call", holdsSystemSleep: true, holdsDisplaySleep: true)
        ],
        devices: [BluetoothDevice(name: "Headphones", percent: 15), BluetoothDevice(name: "Mouse", percent: nil)])
    await model.open()
    model.send(.select(.battery))
    await model.waitForBattery()
    let page = model.content().battery
    #expect(page.energy.map(\.rank) == ["High"])
    #expect(page.sleep.map(\.label) == ["Video call"])
    #expect(page.devices.contains { $0.value.contains("charge soon") })
    #expect(page.devices.contains { $0.value == "not shown" })
    #expect(page.tiles.allSatisfy { $0.note == "Run a checkup" })
    #expect(page.advice.title == "I have not checked the battery yet")
    #expect(page.title != "Battery: healthy")
}

@MainActor
@Test func noBatteryHomeSaysSo() async {
    let model = batteryModel(health: .none)
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    guard case .home(let home) = model.content().phase else {
        Issue.record("expected home")
        return
    }
    #expect(home.parts.last { $0.area == .battery }?.value == "No battery")
    #expect(home.mood != .puzzled)
}

@MainActor
@Test func failedHealthIsNotCalledHealthy() async {
    let model = batteryModel(healthFails: true)
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    model.send(.select(.battery))
    await model.waitForBattery()
    #expect(model.content().battery.title == "Battery: could not check")
    #expect(model.content().battery.healthFailed == "Nothing was changed.")
}

@MainActor
@Test func batteryPageTextHoldsNoPathOrAddress() async {
    let model = batteryModel()
    await model.open()
    model.send(.select(.battery))
    await model.waitForBattery()
    let page = model.content().battery
    let texts = [page.title, page.subtitle, page.advice.title, page.advice.text] + page.tiles.map(\.value)
    #expect(texts.allSatisfy { !$0.contains("/Library") && !$0.contains(":") })
}
