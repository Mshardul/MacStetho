import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)

@Test func aCollectorPointStoresChargeAndCapacity() {
    let light = LightSample(takenAt: start, batteryPercent: 64, onBattery: true, capacityPercent: 88)
    let point = BackgroundPoint.make(light: light, processes: nil, takenAt: start, processesPerPoint: 8)
    #expect(point?.value(check: "battery", name: "chargePercent") == 64)
    #expect(point?.value(check: "battery", name: "capacityPercent") == 88)
}

@Test func aMissingCapacityIsAGapNotZero() {
    let light = LightSample(takenAt: start, batteryPercent: 64, onBattery: true)
    let point = BackgroundPoint.make(light: light, processes: nil, takenAt: start, processesPerPoint: 8)
    #expect(point?.value(check: "battery", name: "chargePercent") == 64)
    #expect(point?.value(check: "battery", name: "capacityPercent") == nil)
}

@Test func sleepHoldFindingWaitsThirtyMinutesAndClears() {
    var judge = SleepHoldJudge()
    let holder = SleepHolder(
        name: "VideoCall", ownerName: "Video call", holdsSystemSleep: true, holdsDisplaySleep: true)
    #expect(judge.note([holder], at: start, minutes: 30).isEmpty)
    #expect(judge.note([holder], at: start.addingTimeInterval(29 * 60), minutes: 30).isEmpty)
    let found = judge.note([holder], at: start.addingTimeInterval(30 * 60), minutes: 30)
    #expect(found.map(\.id) == ["battery.sleep.Video call"])
    #expect(judge.note([], at: start.addingTimeInterval(31 * 60), minutes: 30).isEmpty)
}

@Test func aCheckupStoresBatteryReadings() throws {
    let result = CheckResult(
        checkID: "battery", area: .battery, outcome: .checked([]),
        readings: [
            Metric(name: "capacityPercent", value: 88, unit: .percent),
            Metric(name: "chargePercent", value: 64, unit: .percent),
            Metric(name: "cycleCount", value: 214, unit: .count),
        ])
    let point = try #require(
        HistoryRecorder.point(from: CheckupResults(results: [result]), takenAt: start, processesPerPoint: 8))
    #expect(point.value(check: "battery", name: "capacityPercent") == 88)
    #expect(point.value(check: "battery", name: "chargePercent") == 64)
}
