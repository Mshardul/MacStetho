import Foundation
import MacStethoCore
import MacStethoSettings

/// A serious problem that has lasted long enough to tell the user about.
public struct Problem: Equatable, Sendable, Identifiable {
    /// What kind of problem it is.
    public enum Kind: Sendable, Hashable {
        case diskFull, stuckApp, newStartup
    }

    /// The prefix of a new-startup problem id. The item's label follows it.
    public static let newStartupPrefix = "startup.new."

    /// A stable id. It holds a name and a time, never a path.
    public let id: String
    /// What kind of problem it is.
    public let kind: Kind
    /// The app's name for a stuck app, or the startup item's display name.
    public let subject: String?
    /// When it started.
    public let since: Date
    /// The owning app's name, when the startup item belongs to one.
    public let ownerName: String?
    /// Where the startup item was found.
    public let startupSource: StartupSource?

    /// A problem.
    public init(
        id: String, kind: Kind, subject: String?, since: Date, ownerName: String? = nil,
        startupSource: StartupSource? = nil
    ) {
        self.id = id
        self.kind = kind
        self.subject = subject
        self.since = since
        self.ownerName = ownerName
        self.startupSource = startupSource
    }
}

/// Turns readings over time into problems that last. It reads nothing itself.
public struct ProblemJudge: Sendable {
    /// The id of the disk problem.
    public static let diskID = "disk.full"

    private static let missesBeforeClear = 2

    private let limits: BackgroundLimits
    private let diskLevel: @Sendable (DiskSpace) -> Level?
    private let stuck: @Sendable (ProcessSamples) -> [StuckProcess]
    private var diskSince: Date?
    private var lastLight: Date?
    private var stuckSince: [StuckProcess: Date] = [:]
    private var misses: [StuckProcess: Int] = [:]
    private var lastRead: Date?

    /// A judge. `diskLevel` says how bad free space is (nil when it is fine) and `stuck` names the stuck processes
    /// of one process read. Both come from the checks, so there is one meaning of each.
    public init(
        limits: BackgroundLimits, diskLevel: @escaping @Sendable (DiskSpace) -> Level?,
        stuck: @escaping @Sendable (ProcessSamples) -> [StuckProcess]
    ) {
        self.limits = limits
        self.diskLevel = diskLevel
        self.stuck = stuck
    }

    /// Whether something is being followed, so sampling stays fast.
    public var tracksSomething: Bool {
        diskSince != nil || !stuckSince.isEmpty
    }

    /// Takes in a light sample. A wait longer than twice the slow interval is a gap, such as a sleep, and does not
    /// count as time the problem lasted.
    public mutating func note(_ light: LightSample) {
        defer { lastLight = light.takenAt }
        if let last = lastLight, light.takenAt.timeIntervalSince(last) > Double(2 * limits.slowSeconds) {
            diskSince = nil
        }
        guard let free = light.diskFreeBytes, let total = light.diskTotalBytes else {
            diskSince = nil
            return
        }
        switch diskLevel(DiskSpace(freeBytes: free, totalBytes: total)) {
        case .serious:
            if diskSince == nil { diskSince = light.takenAt }
        case .needsAttention:
            break
        case nil:
            diskSince = nil
        }
    }

    /// Takes in a process read. A process leaves the list after two reads in which it was not stuck.
    public mutating func note(_ processes: ProcessSamples) {
        let readAt = processes.takenAt
        let longest = max(limits.slowSeconds, limits.processReadMinutes * 60)
        if let last = lastRead, readAt.timeIntervalSince(last) > Double(2 * longest) {
            stuckSince = [:]
            misses = [:]
        }
        lastRead = readAt
        let stuckNow = Set(stuck(processes))
        for process in stuckNow {
            if stuckSince[process] == nil { stuckSince[process] = readAt }
            misses[process] = 0
        }
        for process in Array(stuckSince.keys) where !stuckNow.contains(process) {
            let missed = (misses[process] ?? 0) + 1
            misses[process] = missed
            if missed >= Self.missesBeforeClear {
                stuckSince[process] = nil
                misses[process] = nil
            }
        }
    }

    /// The problems that have lasted long enough at this time, oldest first.
    public func problems(at now: Date) -> [Problem] {
        var found: [Problem] = []
        if let since = diskSince, now.timeIntervalSince(since) >= Double(limits.diskLastsMinutes * 60) {
            found.append(Problem(id: Self.diskID, kind: .diskFull, subject: nil, since: since))
        }
        let lasting = Double(limits.stuckLastsMinutes * 60)
        for (process, since) in stuckSince where now.timeIntervalSince(since) >= lasting {
            found.append(Problem(id: process.id, kind: .stuckApp, subject: process.name, since: since))
        }
        return found.sorted { ($0.since, $0.id) < ($1.since, $1.id) }
    }
}
