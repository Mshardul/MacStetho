import Foundation
import MacStethoCore
import MacStethoSettings
import NetworkCheck

/// The network readers, ledger and limits the collector uses. Connections are not collected here.
public struct NetworkCollectorParts: Sendable {
    /// Per-process bytes from `nettop`.
    public let apps: any AppTrafficReading
    /// The process list used to resolve each pid. Names from `nettop` are ignored.
    public let inventory: any ProcessInventory
    /// Shared day ledger the checkup also writes into.
    public let ledger: NetworkLedger
    /// Leftover floor and related limits.
    public let limits: NetworkLimits
    /// Saves the ledger so today survives a restart. Called when the history is written.
    public let save: (@Sendable (DayLedger) -> Void)?

    /// The parts a collector needs for network work.
    public init(
        apps: any AppTrafficReading, inventory: any ProcessInventory, ledger: NetworkLedger,
        limits: NetworkLimits = .default, save: (@Sendable (DayLedger) -> Void)? = nil
    ) {
        self.apps = apps
        self.inventory = inventory
        self.ledger = ledger
        self.limits = limits
        self.save = save
    }

    /// Parts that read nothing, so a collector without network readers still runs.
    public static func none(processReadInterval: Duration) -> NetworkCollectorParts {
        NetworkCollectorParts(
            apps: NoAppTraffic(), inventory: NoProcessInventory(),
            ledger: NetworkLedger(DayLedger(processReadInterval: processReadInterval)))
    }
}

/// A `nettop` reader that cannot read.
struct NoAppTraffic: AppTrafficReading {
    func sample() async throws -> [AppTrafficSample] { throw ReadError.unavailable }
}

/// A process inventory that cannot read.
struct NoProcessInventory: ProcessInventory {
    func inventory(limit: Int, gap: Duration) async throws -> ProcessInventorySnapshot {
        throw ReadError.unavailable
    }
}

/// Light-sample rates, the day ledger, `nettop` on the process-read cadence, and leftover re-judgement.
struct NetworkCollector {
    private static let inventoryLimit = 10_000

    let parts: NetworkCollectorParts
    var previous: LightSample?
    var leftoverFindings: [Finding] = []
    private var pauseStarted: Date?
    private var recordingOffStarted: Date?
    private var nettopInFlight = false

    /// The live rates from this sample and the one before. The first sample after launch or wake has none.
    func withRates(_ light: LightSample) -> LightSample {
        let rates = Self.rates(from: previous, to: light)
        return light.withNetworkRates(receive: rates.receive, send: rates.send)
    }

    /// Adds interface counters to the whole-Mac ledger. A missing read is a gap, never zero.
    func noteInterface(_ light: LightSample) {
        guard let received = light.networkReceivedBytes, let sent = light.networkSentBytes else { return }
        parts.ledger.update {
            $0.addInterfaceSample(InterfaceCounters(receivedBytes: received, sentBytes: sent), at: light.takenAt)
        }
    }

    /// Records that the Mac is asleep or the display is off. The next sample after wake has no rate.
    mutating func notePause(at now: Date) {
        if pauseStarted == nil { pauseStarted = now }
        previous = nil
    }

    /// Records the pause that ended, so sleep does not mark the day incomplete.
    mutating func noteWake(at now: Date) {
        guard let start = pauseStarted else { return }
        notePause(from: start, until: now)
        pauseStarted = nil
        previous = nil
    }

    /// A gap longer than the wait, host slack and tick work is sleep or display-off. The next sample has no rate.
    mutating func noteSilentGap(until now: Date, longerThan limit: TimeInterval) {
        guard let previous, now.timeIntervalSince(previous.takenAt) > limit else { return }
        notePause(from: previous.takenAt, until: now)
        self.previous = nil
    }

    /// Records the pause once. Sleep and display-off are told apart by nobody here, and both are the same pause to
    /// the ledger, so the day does not look incomplete.
    private func notePause(from start: Date, until end: Date) {
        parts.ledger.update { $0.noteSleep(from: start, until: end) }
    }

    /// Records that recording is off. Any awake stretch of that marks the day incomplete.
    mutating func noteRecording(_ recording: Bool, at now: Date) {
        if recording {
            if let start = recordingOffStarted {
                parts.ledger.update { $0.noteRecordingOff(from: start, until: now) }
                recordingOffStarted = nil
            }
        } else if let start = recordingOffStarted {
            // Still off: record the stretch so far and carry on from here, so the notes do not overlap and grow.
            parts.ledger.update { $0.noteRecordingOff(from: start, until: now) }
            recordingOffStarted = now
        } else {
            recordingOffStarted = now
        }
    }

    /// Runs `nettop` once, updates the app ledger, and re-judges leftover findings. A failed read is a gap.
    mutating func readApps(at now: Date, light: LightSample) async {
        guard !nettopInFlight else { return }
        nettopInFlight = true
        defer { nettopInFlight = false }
        let sample: [AppTrafficSample]
        let listing: ProcessInventorySnapshot
        do {
            sample = try await parts.apps.sample()
            listing = try await parts.inventory.inventory(limit: Self.inventoryLimit, gap: .zero)
        } catch {
            return
        }
        let resolved = Self.resolve(sample, listing: listing.processes)
        parts.ledger.update { $0.addAppSample(resolved, at: now) }
        leftoverFindings = Self.leftovers(
            ledger: parts.ledger.snapshot, listing: listing.processes, light: light, limits: parts.limits)
    }

    /// Whole-Mac bytes today, or nil when no interface sample has been taken.
    var wholeMacToday: WholeMacToday? { parts.ledger.snapshot.wholeMacToday }

    /// Hands the ledger to the saver, if there is one.
    func saveLedger() { parts.save?(parts.ledger.snapshot) }

    private static func rates(from previous: LightSample?, to current: LightSample) -> (
        receive: Double?, send: Double?
    ) {
        guard let previous else { return (nil, nil) }
        let seconds = current.takenAt.timeIntervalSince(previous.takenAt)
        guard seconds > 0 else { return (nil, nil) }
        return (
            rate(from: previous.networkReceivedBytes, to: current.networkReceivedBytes, seconds: seconds),
            rate(from: previous.networkSentBytes, to: current.networkSentBytes, seconds: seconds)
        )
    }

    private static func rate(from start: UInt64?, to end: UInt64?, seconds: TimeInterval) -> Double? {
        guard let start, let end, end >= start else { return nil }
        return Double(end - start) / seconds
    }

    private static func resolve(_ sample: [AppTrafficSample], listing: [InventoryProcess]) -> [ResolvedAppTraffic] {
        let byPid = Dictionary(listing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return sample.compactMap { row in
            guard let process = byPid[row.pid], let startedAt = process.startedAt else { return nil }
            return ResolvedAppTraffic(
                name: process.name, startedAt: startedAt, owner: process.owner, isSystem: process.isSystem,
                receivedBytes: row.receivedBytes, sentBytes: row.sentBytes)
        }
    }

    private static func leftovers(
        ledger: DayLedger, listing: [InventoryProcess], light: LightSample, limits: NetworkLimits
    ) -> [Finding] {
        let owners = Set(
            listing.compactMap { process -> String? in
                guard !process.isSystem, case .app(let name, _) = process.owner else { return nil }
                return name
            })
        let facts = NetworkFacts(
            ledger: ledger, receiveRate: light.networkReceiveRate ?? 0, sendRate: light.networkSendRate ?? 0,
            runningOwners: owners, takenAt: light.takenAt, dayIncomplete: ledger.isIncomplete(at: light.takenAt))
        let check = NetworkCheck(
            readers: NetworkCheckReaders(
                interfaces: UnusedInterfaces(), apps: NoAppTraffic(), processes: NoProcessInventory()),
            ledger: NetworkLedger(ledger), limits: limits)
        return check.judge(facts)
    }
}

/// How long a silent gap may be before it is treated as sleep. Host sleep may run 10% long, and a tick
/// may spend process-sample time plus the `nettop` timeout before the next stamp.
func silentGapLimit(settings: AppSettings, lastWait: Duration?) -> TimeInterval {
    let wait = lastWait.map { Double($0.components.seconds) } ?? Double(settings.background.slowSeconds)
    let processWork =
        Double(settings.processor.samples) * Double(settings.processor.spacingMilliseconds) / 1_000
    let tickWork = processWork + Double(settings.network.nettopTimeoutSeconds) + 5
    return wait + wait / 10 + tickWork
}

/// Interface counters that are not read while judging leftovers from the ledger.
private struct UnusedInterfaces: InterfaceTrafficReading {
    func counters() async throws -> InterfaceCounters { throw ReadError.unavailable }
}
