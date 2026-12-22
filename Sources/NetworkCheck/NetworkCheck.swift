import Foundation
import MacStethoCore
import MacStethoSettings

/// The readers and clock `NetworkCheck` uses. Grouped so the check stays within four init values.
public struct NetworkCheckReaders: Sendable {
    /// Whole-Mac interface counters.
    public let interfaces: any InterfaceTrafficReading
    /// One `nettop` sample of per-process bytes.
    public let apps: any AppTrafficReading
    /// The process list used to resolve each pid. Names from `nettop` are ignored.
    public let processes: any ProcessInventory

    /// The three readers a checkup needs.
    public init(
        interfaces: any InterfaceTrafficReading, apps: any AppTrafficReading, processes: any ProcessInventory
    ) {
        self.interfaces = interfaces
        self.apps = apps
        self.processes = processes
    }
}

/// Time and waiting for the live rate samples.
public struct NetworkCheckClock: Sendable {
    /// The current time.
    public let now: @Sendable () -> Date
    /// Waits between rate samples.
    public let pause: @Sendable (Duration) async throws -> Void

    /// A clock that tests can replace.
    public init(
        now: @escaping @Sendable () -> Date,
        pause: @escaping @Sendable (Duration) async throws -> Void
    ) {
        self.now = now
        self.pause = pause
    }

    /// The Mac's clock, waiting with `Task.sleep`.
    public static let live = NetworkCheckClock(now: Date.init, pause: { try await Task.sleep(for: $0) })
}

/// Shared day ledger the checkup writes into. Sleep and recording pauses are noted by the collector.
public final class NetworkLedger: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: DayLedger

    /// A holder around `ledger`.
    public init(_ ledger: DayLedger) {
        stored = ledger
    }

    /// A copy of the ledger as it is now.
    public var snapshot: DayLedger {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    /// Changes the ledger.
    public func update(_ body: (inout DayLedger) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        body(&stored)
    }

    /// Drops today's bytes, the same way Clear history does.
    public func clear() {
        update { $0.clear() }
    }
}

/// Facts from one network checkup: the ledger after the new sample, and the live rates.
public struct NetworkFacts: Equatable, Sendable {
    /// Today's rows and whole-Mac totals.
    public let ledger: DayLedger
    /// Live receive rate, in bytes per second.
    public let receiveRate: Double
    /// Live send rate, in bytes per second.
    public let sendRate: Double
    /// Owning apps that still have a non-system process running.
    public let runningOwners: Set<String>
    /// When the checkup finished.
    public let takenAt: Date
    /// Whether the day is incomplete at `takenAt`.
    public let dayIncomplete: Bool

    /// Facts from one checkup.
    public init(
        ledger: DayLedger, receiveRate: Double, sendRate: Double, runningOwners: Set<String>, takenAt: Date,
        dayIncomplete: Bool
    ) {
        self.ledger = ledger
        self.receiveRate = receiveRate
        self.sendRate = sendRate
        self.runningOwners = runningOwners
        self.takenAt = takenAt
        self.dayIncomplete = dayIncomplete
    }
}

/// Reads whole-Mac traffic and today's bytes per app, and flags a leftover download.
public struct NetworkCheck: Check {
    private static let inventoryLimit = 10_000

    private let readers: NetworkCheckReaders
    private let ledger: NetworkLedger
    private let limits: NetworkLimits
    private let clock: NetworkCheckClock

    /// Stable identity of the check.
    public let id = "network"
    /// The part of the Mac it looks at.
    public let area = Area.network
    /// What the shareable report calls the check.
    public let name: StaticString = "network"

    /// A check that reads through `readers`, writes into `ledger`, and judges by `limits`.
    public init(
        readers: NetworkCheckReaders, ledger: NetworkLedger, limits: NetworkLimits,
        clock: NetworkCheckClock = .live
    ) {
        self.readers = readers
        self.ledger = ledger
        self.limits = limits
        self.clock = clock
    }

    /// Two or more interface samples for the live rate, then one `nettop` sample into the ledger.
    public func collect() async throws -> NetworkFacts {
        guard limits.isValid else { throw ReadError.unavailable }
        let rates = try await liveRates()
        let sample = try await readers.apps.sample()
        let listing = try await readers.processes.inventory(limit: Self.inventoryLimit, gap: .zero)
        let resolved = resolve(sample, listing: listing.processes)
        let takenAt = clock.now()
        ledger.update { $0.addAppSample(resolved, at: takenAt) }
        let stored = ledger.snapshot
        guard stored.wholeMacToday != nil else { throw ReadError.unavailable }
        return NetworkFacts(
            ledger: stored, receiveRate: rates.receive, sendRate: rates.send,
            runningOwners: runningOwners(in: listing.processes), takenAt: takenAt,
            dayIncomplete: stored.isIncomplete(at: takenAt))
    }

    /// Leftover downloads, at most 3, busiest closed portion first.
    public func judge(_ facts: NetworkFacts) -> [Finding] {
        NetworkJudgement.findings(facts, limits: limits)
    }

    /// Today's bytes, the live rates, leftover count, and whether the day is incomplete.
    public func readings(_ facts: NetworkFacts) -> [Metric] {
        NetworkJudgement.readings(facts, limits: limits)
    }

    /// Numbers and categories only. No app names and no addresses.
    public func reportLines(_ facts: NetworkFacts) -> [ReportLine] {
        NetworkJudgement.reportLines(facts)
    }

    /// Apps ranked by bytes today.
    public func details(_ facts: NetworkFacts) -> ResourceDetails? {
        NetworkJudgement.details(facts, limits: limits)
    }

    private func liveRates() async throws -> (receive: Double, send: Double) {
        var samples: [(InterfaceCounters, Date)] = []
        for index in 0..<limits.rateSamples {
            if index > 0 { try await clock.pause(.milliseconds(limits.rateSpacingMilliseconds)) }
            let counters = try await readers.interfaces.counters()
            let taken = clock.now()
            // The whole-Mac total is written here too, so a checkup run first still has a day total to judge by.
            ledger.update { $0.addInterfaceSample(counters, at: taken) }
            samples.append((counters, taken))
        }
        guard let first = samples.first, let last = samples.last else { throw ReadError.unavailable }
        let seconds = last.1.timeIntervalSince(first.1)
        // A counter that fell was reset: no rate can be told from it, and none is made up.
        guard seconds > 0, last.0.receivedBytes >= first.0.receivedBytes, last.0.sentBytes >= first.0.sentBytes
        else { throw ReadError.unavailable }
        return (
            Double(last.0.receivedBytes - first.0.receivedBytes) / seconds,
            Double(last.0.sentBytes - first.0.sentBytes) / seconds
        )
    }

    private func resolve(_ sample: [AppTrafficSample], listing: [InventoryProcess]) -> [ResolvedAppTraffic] {
        let byPid = Dictionary(listing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return sample.compactMap { row in
            guard let process = byPid[row.pid], let startedAt = process.startedAt else { return nil }
            return ResolvedAppTraffic(
                name: process.name, startedAt: startedAt, owner: process.owner, isSystem: process.isSystem,
                receivedBytes: row.receivedBytes, sentBytes: row.sentBytes)
        }
    }

    private func runningOwners(in listing: [InventoryProcess]) -> Set<String> {
        Set(
            listing.compactMap { process in
                guard !process.isSystem, case .app(let name, _) = process.owner else { return nil }
                return name
            })
    }
}
