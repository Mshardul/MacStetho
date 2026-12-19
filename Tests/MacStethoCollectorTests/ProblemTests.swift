import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoSettings
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private let gigabyte: Int64 = 1_000_000_000

private func minutes(_ count: Double) -> Date { start.addingTimeInterval(count * 60) }

/// The disk is serious below 10 GB and needs attention below 30 GB, like the defaults.
private func level(_ space: DiskSpace) -> Level? {
    if space.freeBytes < 10 * gigabyte { return .serious }
    return space.freeBytes < 30 * gigabyte ? .needsAttention : nil
}

/// A process is stuck when it is at 90% or more in the last sample.
private func stuckOnes(_ samples: ProcessSamples) -> [StuckProcess] {
    (samples.samples.last ?? []).filter { $0.processorPercent >= 90 }.map {
        StuckProcess(name: $0.name, startedAt: $0.startedAt, ownerName: nil)
    }
}

private func judge() -> ProblemJudge {
    ProblemJudge(limits: .default, diskLevel: level, stuck: stuckOnes)
}

private func light(_ time: Date, freeGigabytes: Int64) -> LightSample {
    LightSample(takenAt: time, diskFreeBytes: freeGigabytes * gigabyte, diskTotalBytes: 500 * gigabyte)
}

private func read(_ name: String, started: Double, percent: Double) -> ProcessReading {
    ProcessReading(
        id: Int32(started), startedAt: start.addingTimeInterval(started), name: name, owner: .none, isSystem: false,
        processorPercent: percent, cpuSeconds: 100, memoryBytes: 1_000_000, listeningPorts: [])
}

private func processes(_ list: [ProcessReading], at time: Date) -> ProcessSamples {
    ProcessSamples(samples: [list, list, list], coreCount: 8, takenAt: time)
}

private let enabled: Set<Problem.Kind> = [.diskFull, .stuckApp]

@Test func diskAlertsOnlyAfterItLastsAndOnceUntilItClearsAndReturns() {
    var judge = judge()
    var ledger = AlertLedger()
    var alertMinutes: [Int] = []
    func step(_ minute: Int, free: Int64) {
        let time = minutes(Double(minute))
        judge.note(light(time, freeGigabytes: free))
        let delivered = ledger.toDeliver(
            problems: judge.problems(at: time), now: time, mutedUntil: [:], enabled: enabled)
        if !delivered.isEmpty { alertMinutes.append(minute) }
    }
    for minute in 0...30 { step(minute, free: 5) }
    #expect(alertMinutes == [10])
    // Back above "needs attention", then low again: a new problem, a new alert after it lasts.
    step(31, free: 40)
    for minute in 32...45 { step(minute, free: 5) }
    #expect(alertMinutes == [10, 42])
}

@Test func aGapIsNotLastingTime() {
    var judge = judge()
    judge.note(light(minutes(0), freeGigabytes: 5))
    // The Mac slept: the next sample is eleven minutes later, more than twice the slow interval.
    judge.note(light(minutes(11), freeGigabytes: 5))
    #expect(judge.problems(at: minutes(11)).isEmpty)
    #expect(judge.problems(at: minutes(21)).count == 1)
}

@Test func aRestartedProcessStartsItsLastingTimeAgain() {
    var judge = judge()
    func readAt(_ minute: Double, started: Double) {
        judge.note(processes([read("Photo tool", started: started, percent: 97)], at: minutes(minute)))
    }
    for minute in stride(from: 0.0, through: 15.0, by: 5.0) { readAt(minute, started: 1) }
    for minute in stride(from: 20.0, through: 35.0, by: 5.0) { readAt(minute, started: 2) }
    #expect(judge.problems(at: minutes(35)).isEmpty)
    readAt(40, started: 2)
    let found = judge.problems(at: minutes(40))
    #expect(found.count == 1)
    #expect(found.first?.subject == "Photo tool")
    #expect(found.first?.since == minutes(20))
}

@Test func muteSkipsOnlyThatProblemAndEndsOnItsOwn() {
    var judge = judge()
    for minute in stride(from: 0.0, through: 25.0, by: 5.0) {
        judge.note(
            processes(
                [read("Photo tool", started: 1, percent: 97), read("Video tool", started: 2, percent: 96)],
                at: minutes(minute)))
    }
    let all = judge.problems(at: minutes(25))
    #expect(all.count == 2)
    let photo = all.first { $0.subject == "Photo tool" }
    var ledger = AlertLedger()
    let muted = [photo?.id ?? "": minutes(60 * 12)]
    let first = ledger.toDeliver(problems: all, now: minutes(25), mutedUntil: muted, enabled: enabled)
    #expect(first.map(\.subject) == ["Video tool"])
    // The muted one still shows in the problems; it alerts once the mute is over.
    let later = ledger.toDeliver(problems: all, now: minutes(60 * 13), mutedUntil: muted, enabled: enabled)
    #expect(later.map(\.subject) == ["Photo tool"])
    // A kind that is switched off never alerts.
    var quiet = AlertLedger()
    #expect(quiet.toDeliver(problems: all, now: minutes(25), mutedUntil: [:], enabled: [.diskFull]).isEmpty)
}

@Test func theCadenceFollowsTheContext() {
    let limits = BackgroundLimits.default
    func wait(_ context: CollectorContext, tracking: Bool = false) -> Duration? {
        Cadence.interval(for: context, tracking: tracking, limits: limits)
    }
    #expect(wait(CollectorContext()) == .seconds(60))
    #expect(wait(CollectorContext(onBattery: true)) == .seconds(300))
    #expect(wait(CollectorContext(lowPowerMode: true)) == .seconds(300))
    #expect(wait(CollectorContext(onBattery: true, panelOpen: true)) == .seconds(15))
    #expect(wait(CollectorContext(), tracking: true) == .seconds(15))
    #expect(wait(CollectorContext(asleep: true, panelOpen: true)) == nil)
}
