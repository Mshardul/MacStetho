/// The part of the Mac a check or finding belongs to.
public enum Area: String, CaseIterable, Codable, Sendable {
    case processor, memory, disk, battery, network, apps, startup
}

/// How much a finding matters.
public enum Level: String, Codable, Comparable, Sendable {
    case needsAttention, serious

    /// Whether the first is milder than the second.
    public static func < (lhs: Level, rhs: Level) -> Bool {
        lhs == .needsAttention && rhs == .serious
    }
}

/// How much an action can cost the user.
public enum Risk: String, Codable, Sendable {
    case safe, careful, risky
}

/// What a metric's value counts.
public enum MetricUnit: String, Codable, Sendable {
    case bytes, percent, count
}

/// One number behind a finding.
public struct Metric: Codable, Equatable, Sendable {
    /// What the number is.
    public let name: String
    /// The number itself.
    public let value: Double
    /// What the number counts.
    public let unit: MetricUnit

    /// One number with its unit.
    public init(name: String, value: Double, unit: MetricUnit) {
        self.name = name
        self.value = value
        self.unit = unit
    }
}

/// Something the user can do about a finding.
public struct Action: Codable, Equatable, Sendable {
    /// Stable identity of the action.
    public let id: String
    /// What the user sees.
    public let title: String
    /// How much it can cost.
    public let risk: Risk

    /// An action with its risk level.
    public init(id: String, title: String, risk: Risk) {
        self.id = id
        self.title = title
        self.risk = risk
    }
}

/// Something a check found worth mentioning.
public struct Finding: Codable, Equatable, Identifiable, Sendable {
    /// Stable identity, so the finding can be ignored later.
    public let id: String
    /// The part of the Mac it concerns.
    public let area: Area
    /// How much it matters.
    public let level: Level
    /// A few words naming the problem.
    public let title: String
    /// Why it matters.
    public let explanation: String
    /// The numbers behind it.
    public let metrics: [Metric]
    /// What can be done about it.
    public let actions: [Action]

    /// A finding with its explanation.
    public init(
        id: String, area: Area, level: Level, title: String, explanation: String,
        metrics: [Metric] = [], actions: [Action] = []
    ) {
        self.id = id
        self.area = area
        self.level = level
        self.title = title
        self.explanation = explanation
        self.metrics = metrics
        self.actions = actions
    }
}

/// Why a check could not run. Fixed values, so no private text gets into results.
public enum CouldNotCheckReason: String, Codable, Sendable {
    case permissionDenied, unavailable, failed
}

/// How a check ended.
public enum CheckOutcome: Codable, Equatable, Sendable {
    /// It ran and found these, possibly nothing.
    case checked([Finding])
    /// It could not run.
    case couldNotCheck(CouldNotCheckReason)
}

/// The result of one check.
public struct CheckResult: Codable, Equatable, Sendable {
    /// Which check this is.
    public let checkID: String
    /// The part of the Mac it looks at.
    public let area: Area
    /// How it ended.
    public let outcome: CheckOutcome
    /// The numbers it read, whether or not anything is wrong.
    public let readings: [Metric]
    /// What the check puts in the shareable report. Never written out or read back.
    public private(set) var report: [ReportLine] = []
    /// The list the check's page is built from. Never written out or read back with the result. The history
    /// copies a few busy lines into its own private, encrypted store.
    public private(set) var details: ResourceDetails?
    /// What a cleanup could remove. Never written out or read back, so no path is ever saved.
    public private(set) var cleanup: [CleanupItem] = []

    private enum CodingKeys: String, CodingKey {
        case checkID, area, outcome, readings
    }

    /// The result of one check.
    public init(
        checkID: String, area: Area, outcome: CheckOutcome, readings: [Metric] = [], report: [ReportLine] = [],
        details: ResourceDetails? = nil, cleanup: [CleanupItem] = []
    ) {
        self.checkID = checkID
        self.area = area
        self.outcome = outcome
        self.readings = readings
        self.report = report
        self.details = details
        self.cleanup = cleanup
    }
}

/// The results of one checkup.
public struct CheckupResults: Codable, Equatable, Sendable {
    /// One entry for each check that ran.
    public let results: [CheckResult]

    /// The results of one checkup.
    public init(results: [CheckResult]) {
        self.results = results
    }
}
