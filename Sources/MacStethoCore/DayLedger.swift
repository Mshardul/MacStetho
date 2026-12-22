import Foundation

/// Today's per-app and whole-Mac bytes. The file that keeps it lives in `MacStethoSystem`.
public struct DayLedger: Equatable, Sendable {
    let processReadInterval: Duration
    let calendar: Calendar
    var dayStart: Date?
    var processes: [ProcessKey: ProcessTally] = [:]
    var interfaceReceivedBaseline: UInt64?
    var interfaceSentBaseline: UInt64?
    var interfaceReceivedToday: UInt64 = 0
    var interfaceSentToday: UInt64 = 0
    var sawInterfaceSample = false
    var appSampleTimes: [Date] = []
    var pauses: [ClosedRange<Date>] = []
    var recordingOff: [ClosedRange<Date>] = []

    /// A ledger that judges incomplete days against this process-read interval.
    public init(processReadInterval: Duration, calendar: Calendar = .current) {
        self.processReadInterval = processReadInterval
        self.calendar = calendar
    }

    /// Today's rows, grouped under the owning app when there is one. Empty until a rise has been recorded.
    public var rows: [DayLedgerRow] { groupedRows() }

    /// Whole-Mac bytes today, or nil when no interface sample has been taken. Not the sum of `rows`.
    public var wholeMacToday: WholeMacToday? {
        guard sawInterfaceSample else { return nil }
        return WholeMacToday(receivedBytes: interfaceReceivedToday, sentBytes: interfaceSentToday)
    }

    /// Whether the day is incomplete at `now`. Sleep and display-off do not make it incomplete.
    public func isIncomplete(at now: Date) -> Bool { coverage(at: now).isIncomplete }

    /// Adds one resolved `nettop` sample. The first sighting of a process today stores a baseline and adds nothing.
    public mutating func addAppSample(_ processes: [ResolvedAppTraffic], at takenAt: Date) {
        adoptDay(of: takenAt)
        appSampleTimes.append(takenAt)
        for process in processes { apply(process) }
    }

    /// Adds one interface reading. The first sample of the day is the baseline. A fall is a new baseline.
    public mutating func addInterfaceSample(_ counters: InterfaceCounters, at takenAt: Date) {
        adoptDay(of: takenAt)
        applyInterface(counters)
    }

    /// Records that the Mac was asleep. This pause does not mark the day incomplete.
    public mutating func noteSleep(from start: Date, until end: Date) {
        adoptDay(of: end)
        addPause(from: start, until: end)
    }

    /// Records that the display was off. This pause does not mark the day incomplete.
    public mutating func noteDisplayOff(from start: Date, until end: Date) {
        adoptDay(of: end)
        addPause(from: start, until: end)
    }

    /// Records that recording was off. Any awake stretch of that marks the day incomplete.
    public mutating func noteRecordingOff(from start: Date, until end: Date) {
        guard end > start else { return }
        adoptDay(of: end)
        recordingOff.append(start...end)
    }

    /// Starts a new local day. Bytes from the day that ended are dropped. Notes that overlap the new day stay.
    public mutating func resetAtMidnight(_ now: Date) {
        let nextDay = calendar.startOfDay(for: now)
        clearCounts()
        keepNotes(overlapping: nextDay)
        dayStart = nextDay
    }

    /// Drops today's bytes, the same way Clear history does.
    public mutating func clear() {
        clearCounts()
        pauses = []
        recordingOff = []
        dayStart = nil
    }
}

extension DayLedger {
    private var intervalSeconds: TimeInterval {
        let parts = processReadInterval.components
        return TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / 1_000_000_000_000_000_000
    }

    private func coverage(at now: Date) -> DayCoverage {
        let start = calendar.startOfDay(for: now)
        let times = appSampleTimes.filter { calendar.startOfDay(for: $0) == start }
        return DayCoverage(
            dayStart: start, interval: intervalSeconds, sampleTimes: times, pauses: pauses,
            recordingOff: recordingOff, now: now)
    }

    private mutating func adoptDay(of moment: Date) {
        let start = calendar.startOfDay(for: moment)
        // A note that ends on an earlier day never rolls the ledger back.
        if let current = dayStart, start <= current { return }
        resetAtMidnight(moment)
    }

    private mutating func addPause(from start: Date, until end: Date) {
        guard end > start else { return }
        pauses.append(start...end)
    }

    private mutating func apply(_ process: ResolvedAppTraffic) {
        let key = ProcessKey(name: process.name, startedAt: process.startedAt)
        if var tally = processes[key] {
            tally.add(process)
            processes[key] = tally
        } else {
            processes[key] = ProcessTally(baseline: process)
        }
    }

    private mutating func applyInterface(_ counters: InterfaceCounters) {
        if let received = interfaceReceivedBaseline, let sent = interfaceSentBaseline {
            interfaceReceivedToday += counters.receivedBytes >= received ? counters.receivedBytes - received : 0
            interfaceSentToday += counters.sentBytes >= sent ? counters.sentBytes - sent : 0
        }
        interfaceReceivedBaseline = counters.receivedBytes
        interfaceSentBaseline = counters.sentBytes
        sawInterfaceSample = true
    }

    private mutating func clearCounts() {
        processes = [:]
        interfaceReceivedBaseline = nil
        interfaceSentBaseline = nil
        interfaceReceivedToday = 0
        interfaceSentToday = 0
        sawInterfaceSample = false
        appSampleTimes = []
    }

    private mutating func keepNotes(overlapping dayStart: Date) {
        pauses = pauses.filter { $0.upperBound > dayStart }
        recordingOff = recordingOff.filter { $0.upperBound > dayStart }
    }

    private func groupedRows() -> [DayLedgerRow] {
        var groups: [RowKey: RowBuild] = [:]
        for tally in processes.values where tally.recordedBytes > 0 {
            let key = RowKey(name: tally.rowName, owned: tally.isOwned)
            var build = groups[key] ?? RowBuild(name: tally.rowName, owned: tally.isOwned)
            build.add(tally)
            groups[key] = build
        }
        return groups.values.map(\.row).sorted { lhs, rhs in
            let left = lhs.receivedBytes + lhs.sentBytes
            let right = rhs.receivedBytes + rhs.sentBytes
            return left != right ? left > right : lhs.name < rhs.name
        }
    }
}

struct ProcessKey: Hashable, Sendable, Codable {
    var name: String
    var startedAt: Date
}

struct ProcessTally: Equatable, Sendable, Codable {
    var name: String
    var owner: OwnerApp
    var isSystem: Bool
    var lastReceived: UInt64
    var lastSent: UInt64
    var receivedBytes: UInt64 = 0
    var sentBytes: UInt64 = 0
    var bytesWhileOpen: UInt64 = 0
    var bytesWhileClosed: UInt64 = 0

    var recordedBytes: UInt64 { receivedBytes + sentBytes }
    var isOwned: Bool { if case .app = owner { return true } else { return false } }
    var rowName: String { if case .app(let ownerName, _) = owner { return ownerName } else { return name } }

    init(baseline process: ResolvedAppTraffic) {
        name = process.name
        owner = process.owner
        isSystem = process.isSystem
        lastReceived = process.receivedBytes
        lastSent = process.sentBytes
    }

    mutating func add(_ process: ResolvedAppTraffic) {
        owner = process.owner
        isSystem = process.isSystem
        // A fall in one direction is a restart or a reset of that counter: it becomes the new baseline and adds
        // nothing. The other direction still counts its own rise.
        let receivedRise = process.receivedBytes >= lastReceived ? process.receivedBytes - lastReceived : 0
        let sentRise = process.sentBytes >= lastSent ? process.sentBytes - lastSent : 0
        lastReceived = process.receivedBytes
        lastSent = process.sentBytes
        receivedBytes += receivedRise
        sentBytes += sentRise
        split(receivedRise + sentRise, owner: process.owner)
    }

    private mutating func split(_ rise: UInt64, owner: OwnerApp) {
        guard case .app(_, let isRunning) = owner else { return }
        if isRunning { bytesWhileOpen += rise } else { bytesWhileClosed += rise }
    }
}

/// An app and a loose process with the same name stay separate rows.
private struct RowKey: Hashable {
    var name: String
    var owned: Bool
}

private struct RowBuild {
    var name: String
    var owned: Bool
    var receivedBytes: UInt64 = 0
    var sentBytes: UInt64 = 0
    var bytesWhileOpen: UInt64 = 0
    var bytesWhileClosed: UInt64 = 0
    var ownerIsRunning: Bool?
    var isSystem = true
    var processNames: [String] = []

    mutating func add(_ tally: ProcessTally) {
        receivedBytes += tally.receivedBytes
        sentBytes += tally.sentBytes
        bytesWhileOpen += tally.bytesWhileOpen
        bytesWhileClosed += tally.bytesWhileClosed
        if case .app(_, let isRunning) = tally.owner { ownerIsRunning = isRunning }
        isSystem = isSystem && tally.isSystem
        if !processNames.contains(tally.name) { processNames.append(tally.name) }
    }

    var row: DayLedgerRow {
        DayLedgerRow(
            name: name, receivedBytes: receivedBytes, sentBytes: sentBytes,
            bytesWhileOpen: owned ? bytesWhileOpen : nil, bytesWhileClosed: owned ? bytesWhileClosed : nil,
            ownerIsRunning: owned ? ownerIsRunning : nil, isSystem: isSystem, processNames: processNames.sorted())
    }
}

private struct DayCoverage {
    var dayStart: Date
    var interval: TimeInterval
    var sampleTimes: [Date]
    var pauses: [ClosedRange<Date>]
    var recordingOff: [ClosedRange<Date>]
    var now: Date

    var isIncomplete: Bool { missingOrLateFirstSample || hasLongAwakeGap || recordingOffWhileAwake }

    private var missingOrLateFirstSample: Bool {
        awakeDuration(from: dayStart, to: sampleTimes.min() ?? now) > interval
    }

    private var hasLongAwakeGap: Bool {
        let times = sampleTimes.sorted()
        let between = times.indices.dropFirst().contains { index in
            awakeDuration(from: times[index - 1], to: times[index]) > interval * 2
        }
        guard let last = times.last else { return between }
        return between || awakeDuration(from: last, to: now) > interval * 2
    }

    private var recordingOffWhileAwake: Bool {
        recordingOff.contains { span in
            let start = max(span.lowerBound, dayStart)
            let stop = min(span.upperBound, now)
            return stop > start && awakeDuration(from: start, to: stop) > 0
        }
    }

    private func awakeDuration(from start: Date, to end: Date) -> TimeInterval {
        guard end > start else { return 0 }
        return max(0, end.timeIntervalSince(start) - pausedDuration(from: start, to: end))
    }

    private func pausedDuration(from start: Date, to end: Date) -> TimeInterval {
        mergedPauses.reduce(0) { sum, pause in
            let overlapStart = max(pause.lowerBound, start)
            let overlapEnd = min(pause.upperBound, end)
            return sum + max(0, overlapEnd.timeIntervalSince(overlapStart))
        }
    }

    private var mergedPauses: [ClosedRange<Date>] {
        pauses.sorted { $0.lowerBound < $1.lowerBound }.reduce(into: []) { merged, pause in
            if let last = merged.last, pause.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound...max(last.upperBound, pause.upperBound)
            } else {
                merged.append(pause)
            }
        }
    }
}
