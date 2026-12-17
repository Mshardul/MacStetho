import Darwin
import Foundation
import MacStethoCore

/// One process as read at one moment, with its owner already worked out and its path gone.
struct ProcessSnapshot: Sendable {
    let id: Int32
    let startedAt: Date
    let name: String
    let owner: OwnerApp
    let isSystem: Bool
    /// Total processor time used since it started.
    let cpuSeconds: Double
    let memoryBytes: Int64

    /// This process as a reading, with its share of a core over an interval and its listening ports.
    func reading(processorPercent: Double, listeningPorts: [Int]) -> ProcessReading {
        ProcessReading(
            id: id, startedAt: startedAt, name: name, owner: owner, isSystem: isSystem,
            processorPercent: processorPercent, cpuSeconds: cpuSeconds, memoryBytes: memoryBytes,
            listeningPorts: listeningPorts)
    }
}

/// Lists processes with libproc. Checked by hand, never by tests.
///
/// Reads each process's number, start time, executable name, processor time, memory and listening ports.
/// The executable's path is read only to tell its name, its app and whether it is part of macOS, and is
/// never kept. Arguments and environment are never read. A process that ends or refuses mid-read is skipped.
enum ProcessListing {
    /// The most processes a reader hands on, to keep the app light.
    static let mostProcesses = 40

    /// The processes holding most memory now, at most 40, biggest first, with their listening ports.
    ///
    /// One moment gives no interval, so `processorPercent` is 0.
    static func busiestByMemory() throws(ReadError) -> [ProcessReading] {
        let biggest = try snapshot().sorted { ($0.memoryBytes, $1.id) > ($1.memoryBytes, $0.id) }
        return biggest.prefix(mostProcesses).map {
            $0.reading(processorPercent: 0, listeningPorts: LibProc.listeningPorts($0.id))
        }
    }

    /// Every process that could be read now.
    ///
    /// Open apps are told from the paths of all processes, including those of other users whose figures
    /// cannot be read, so a helper of an app run by someone else is not taken for a leftover.
    static func snapshot() throws(ReadError) -> [ProcessSnapshot] {
        let places = try LibProc.allProcessNumbers().map { id in
            (id, LibProc.executablePath(id).flatMap(ExecutablePlace.init(path:)))
        }
        let openApps = Set(places.compactMap { $0.1?.mainProgramOf })
        let found = places.compactMap { RawProcess(id: $0.0, place: $0.1) }
        guard !found.isEmpty else { throw .unavailable }
        return found.map { $0.snapshot(openApps: openApps) }
    }
}

/// A process as libproc gives it, before its app is matched. Never leaves this file.
private struct RawProcess {
    let id: Int32
    let startedAt: Date
    let shortName: String
    let userID: uid_t
    let place: ExecutablePlace?
    let cpuSeconds: Double
    let memoryBytes: Int64

    /// Reads one process whose path said `place`. Nil when it has ended or its figures cannot be read.
    init?(id: Int32, place: ExecutablePlace?) {
        guard let info = LibProc.bsdInfo(id), let usage = LibProc.usage(id) else { return nil }
        self.id = id
        startedAt = Date(
            timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1_000_000)
        shortName = Self.text(info.pbi_name).isEmpty ? Self.text(info.pbi_comm) : Self.text(info.pbi_name)
        userID = info.pbi_uid
        self.place = place
        cpuSeconds = usage.cpuSeconds
        memoryBytes = usage.footprintBytes
    }

    /// The process with its owner told from the set of apps whose main program is running.
    func snapshot(openApps: Set<String>) -> ProcessSnapshot {
        let owner: OwnerApp
        switch place?.app {
        case .helper(let key, let appName): owner = .app(name: appName, isRunning: openApps.contains(key))
        case .outside: owner = .none
        case .unclear, nil: owner = .unknown
        }
        return ProcessSnapshot(
            id: id, startedAt: startedAt, name: place?.name ?? shortName, owner: owner,
            isSystem: place?.isSystem ?? ExecutablePlace.isSystem(userID: userID), cpuSeconds: cpuSeconds,
            memoryBytes: memoryBytes)
    }

    /// A fixed-size C name, up to its first zero byte.
    private static func text<Bytes>(_ bytes: Bytes) -> String {
        withUnsafeBytes(of: bytes) { String(bytes: $0.prefix { $0 != 0 }, encoding: .utf8) ?? "" }
    }
}
