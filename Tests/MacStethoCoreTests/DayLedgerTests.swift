import Foundation
import MacStethoCore
import Testing

private let processReadInterval = Duration.seconds(60)

private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
    return calendar
}

private func dayStart() -> Date {
    utcCalendar().date(from: DateComponents(year: 2_026, month: 12, day: 20)) ?? Date(timeIntervalSince1970: 0)
}

private func at(_ seconds: TimeInterval) -> Date {
    dayStart().addingTimeInterval(seconds)
}

private func makeLedger() -> DayLedger {
    DayLedger(processReadInterval: processReadInterval, calendar: utcCalendar())
}

private func helper(
    received: UInt64, sent: UInt64 = 0, startedAt: Date, ownerOpen: Bool = true, name: String = "MadeUpHelper"
) -> ResolvedAppTraffic {
    ResolvedAppTraffic(
        name: name, startedAt: startedAt, owner: .app(name: "MadeUpApp", isRunning: ownerOpen), isSystem: false,
        receivedBytes: received, sentBytes: sent)
}

private func appRow(_ ledger: DayLedger) -> DayLedgerRow? {
    ledger.rows.first { $0.name == "MadeUpApp" }
}

@Test func firstSightingAddsNothing() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, sent: 40, startedAt: started)], at: at(10))
    #expect(ledger.rows.isEmpty)
    #expect(appRow(ledger) == nil)
}

@Test func aRiseAdds() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, sent: 40, startedAt: started)], at: at(10))
    ledger.addAppSample([helper(received: 1_400, sent: 70, startedAt: started)], at: at(70))
    let row = appRow(ledger)
    #expect(row?.receivedBytes == 400)
    #expect(row?.sentBytes == 30)
}

@Test func aRestartIsANewBaseline() {
    var ledger = makeLedger()
    let firstStart = at(-3_600)
    let restart = at(80)
    ledger.addAppSample([helper(received: 1_000, startedAt: firstStart)], at: at(10))
    ledger.addAppSample([helper(received: 1_400, startedAt: firstStart)], at: at(70))
    ledger.addAppSample([helper(received: 50, startedAt: restart)], at: at(90))
    #expect(appRow(ledger)?.receivedBytes == 400)
    ledger.addAppSample([helper(received: 90, startedAt: restart)], at: at(150))
    #expect(appRow(ledger)?.receivedBytes == 440)
}

@Test func midnightResets() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, startedAt: started)], at: at(10))
    ledger.addAppSample([helper(received: 1_400, startedAt: started)], at: at(70))
    ledger.addInterfaceSample(InterfaceCounters(receivedBytes: 5_000, sentBytes: 800), at: at(10))
    ledger.addInterfaceSample(InterfaceCounters(receivedBytes: 5_400, sentBytes: 900), at: at(70))
    #expect(appRow(ledger)?.receivedBytes == 400)
    #expect(ledger.wholeMacToday?.receivedBytes == 400)
    ledger.resetAtMidnight(at(86_400 + 5))
    #expect(ledger.rows.isEmpty)
    #expect(ledger.wholeMacToday == nil)
    ledger.addAppSample([helper(received: 2_000, startedAt: started)], at: at(86_400 + 10))
    #expect(ledger.rows.isEmpty)
}

@Test func aLateFirstSampleMarksTheDayIncomplete() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, startedAt: started)], at: at(120))
    #expect(ledger.isIncomplete(at: at(120)))
}

@Test func aRiseWhileTheOwningAppIsClosedCountsTowardTheClosedPortion() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, startedAt: started, ownerOpen: true)], at: at(10))
    ledger.addAppSample([helper(received: 1_500, startedAt: started, ownerOpen: false)], at: at(70))
    let row = appRow(ledger)
    #expect(row?.receivedBytes == 500)
    #expect(row?.bytesWhileClosed == 500)
    #expect(row?.bytesWhileOpen == 0)
}

@Test func aRiseWhileTheOwningAppIsOpenCountsTowardTheOpenPortion() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, startedAt: started, ownerOpen: false)], at: at(10))
    ledger.addAppSample([helper(received: 1_500, startedAt: started, ownerOpen: true)], at: at(70))
    let row = appRow(ledger)
    #expect(row?.receivedBytes == 500)
    #expect(row?.bytesWhileOpen == 500)
    #expect(row?.bytesWhileClosed == 0)
}

@Test func sleepAndDisplayOffDoNotMarkTheDayIncomplete() {
    var awake = makeLedger()
    let started = at(-3_600)
    awake.addAppSample([helper(received: 1_000, startedAt: started)], at: at(10))
    awake.addAppSample([helper(received: 1_100, startedAt: started)], at: at(200))
    #expect(awake.isIncomplete(at: at(200)))

    var slept = makeLedger()
    slept.addAppSample([helper(received: 1_000, startedAt: started)], at: at(10))
    slept.noteSleep(from: at(20), until: at(190))
    slept.addAppSample([helper(received: 1_100, startedAt: started)], at: at(200))
    #expect(!slept.isIncomplete(at: at(200)))

    var displayOff = makeLedger()
    displayOff.addAppSample([helper(received: 1_000, startedAt: started)], at: at(10))
    displayOff.noteDisplayOff(from: at(20), until: at(190))
    displayOff.addAppSample([helper(received: 1_100, startedAt: started)], at: at(200))
    #expect(!displayOff.isIncomplete(at: at(200)))
}

@Test func overnightSleepDoesNotMarkTheNewDayIncomplete() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, startedAt: started)], at: at(-60))
    ledger.noteSleep(from: at(-1_800), until: at(7 * 3_600))
    ledger.addAppSample([helper(received: 1_100, startedAt: started)], at: at(7 * 3_600 + 30))
    #expect(!ledger.isIncomplete(at: at(7 * 3_600 + 30)))
}

@Test func aMissingFirstSampleAfterTheAllowedWindowMarksTheDayIncomplete() {
    var ledger = makeLedger()
    ledger.resetAtMidnight(at(0))
    #expect(!ledger.isIncomplete(at: at(30)))
    #expect(ledger.isIncomplete(at: at(120)))
}

@Test func aTrailingAwakeGapMarksTheDayIncomplete() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, startedAt: started)], at: at(10))
    #expect(!ledger.isIncomplete(at: at(70)))
    #expect(ledger.isIncomplete(at: at(200)))
}

@Test func recordingOffAfterTheLastSampleMarksTheDayIncomplete() {
    var ledger = makeLedger()
    let started = at(-3_600)
    ledger.addAppSample([helper(received: 1_000, startedAt: started)], at: at(10))
    ledger.noteRecordingOff(from: at(20), until: at(50))
    #expect(ledger.isIncomplete(at: at(50)))
}
