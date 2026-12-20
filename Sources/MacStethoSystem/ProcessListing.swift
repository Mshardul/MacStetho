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

    /// Every process whose name could be told, including those whose figures were refused.
    ///
    /// A refused figure is nil, never 0. A process is left out only when neither its path nor its short name
    /// can be read.
    static func entries() throws(ReadError) -> [ProcessEntry] {
        let places = try LibProc.allProcessNumbers().map { id in
            (id, LibProc.executablePath(id).flatMap(ExecutablePlace.init(path:)))
        }
        let openApps = Set(places.compactMap { $0.1?.mainProgramOf })
        let found = places.compactMap { id, place -> ProcessEntry? in
            if let raw = RawProcess(id: id, place: place) {
                return ProcessEntry(snapshot: raw.snapshot(openApps: openApps))
            }
            return ProcessEntry(refused: id, place: place, openApps: openApps)
        }
        guard !found.isEmpty else { throw .unavailable }
        return found
    }

    /// The app a program belongs to, told from its place and the set of apps whose main program is running.
    static func owner(of place: ExecutablePlace?, openApps: Set<String>) -> OwnerApp {
        RawProcess.owner(of: place, openApps: openApps)
    }

    /// The executable name of a process, never its path. Nil when it cannot be read.
    static func executableName(_ id: Int32) -> String? {
        LibProc.executablePath(id).flatMap(ExecutablePlace.init(path:))?.name
    }
}

/// One process in the inventory: the snapshot when its figures could be read, and what is known otherwise.
struct ProcessEntry: Sendable {
    let id: Int32
    let startedAt: Date?
    let name: String
    let owner: OwnerApp
    let isSystem: Bool
    /// The full snapshot, or nil when the process refused its figures.
    let snapshot: ProcessSnapshot?
    var memoryBytes: Int64? { snapshot?.memoryBytes }

    fileprivate init(snapshot: ProcessSnapshot) {
        id = snapshot.id
        startedAt = snapshot.startedAt
        name = snapshot.name
        owner = snapshot.owner
        isSystem = snapshot.isSystem
        self.snapshot = snapshot
    }

    /// A process whose figures were refused, known by its path's name, app and place, or else by its short
    /// name. Nil when nothing at all can be read.
    fileprivate init?(refused id: Int32, place: ExecutablePlace?, openApps: Set<String>) {
        let info = LibProc.bsdInfo(id)
        let shortName = info.map(RawProcess.shortName).flatMap { $0.isEmpty ? nil : $0 }
        guard let name = place?.name ?? shortName else { return nil }
        self.id = id
        startedAt = info.map(RawProcess.startDate)
        self.name = name
        owner = RawProcess.owner(of: place, openApps: openApps)
        isSystem = place?.isSystem ?? info.map { ExecutablePlace.isSystem(userID: $0.pbi_uid) } ?? false
        snapshot = nil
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
        startedAt = Self.startDate(info)
        shortName = Self.shortName(info)
        userID = info.pbi_uid
        self.place = place
        cpuSeconds = usage.cpuSeconds
        memoryBytes = usage.footprintBytes
    }

    /// The process with its owner told from the set of apps whose main program is running.
    func snapshot(openApps: Set<String>) -> ProcessSnapshot {
        ProcessSnapshot(
            id: id, startedAt: startedAt, name: place?.name ?? shortName,
            owner: Self.owner(of: place, openApps: openApps),
            isSystem: place?.isSystem ?? ExecutablePlace.isSystem(userID: userID), cpuSeconds: cpuSeconds,
            memoryBytes: memoryBytes)
    }

    /// The app a process belongs to, told from its place and the set of apps whose main program is running.
    static func owner(of place: ExecutablePlace?, openApps: Set<String>) -> OwnerApp {
        switch place?.app {
        case .helper(let key, let appName): .app(name: appName, isRunning: openApps.contains(key))
        case .outside: .none
        case .unclear, nil: .unknown
        }
    }

    /// When the process started.
    static func startDate(_ info: proc_bsdinfo) -> Date {
        Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1_000_000)
    }

    /// The short name libproc gives: its name, or its command name when that is empty.
    static func shortName(_ info: proc_bsdinfo) -> String {
        text(info.pbi_name).isEmpty ? text(info.pbi_comm) : text(info.pbi_name)
    }

    /// A fixed-size C name, up to its first zero byte.
    private static func text<Bytes>(_ bytes: Bytes) -> String {
        withUnsafeBytes(of: bytes) { String(bytes: $0.prefix { $0 != 0 }, encoding: .utf8) ?? "" }
    }
}
