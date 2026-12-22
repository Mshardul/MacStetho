import Foundation
import MacStethoCore

/// What the collector knows after a tick.
public struct CollectorState: Equatable, Sendable {
    /// The last light sample, if any was taken.
    public var lastLight: LightSample?
    /// The problems that have lasted long enough.
    public var problems: [Problem] = []
    /// Whether this tick delivered a new-startup alert.
    public var newStartupAlerted = false
    /// Sleep-hold findings that have lasted long enough. Not alerts.
    public var sleepFindings: [Finding] = []
    /// Leftover-download findings from the last network re-judge. Not alerts.
    public var leftoverFindings: [Finding] = []
    /// How long to wait before the next tick. Nil while the Mac sleeps.
    public var nextInterval: Duration?
    /// Whether the app slowed itself down to stay within its budget.
    public var slowedByGovernor = false
    /// Memory the app holds.
    public var ownMemoryBytes: Int64?
    /// The app's average processor use over the last hour, in percent of one core.
    public var ownProcessorPercentLastHour: Double?

    /// A state. Nothing is known until the collector has ticked.
    public init(
        lastLight: LightSample? = nil, problems: [Problem] = [], nextInterval: Duration? = nil,
        slowedByGovernor: Bool = false, ownMemoryBytes: Int64? = nil, ownProcessorPercentLastHour: Double? = nil,
        newStartupAlerted: Bool = false, sleepFindings: [Finding] = [], leftoverFindings: [Finding] = []
    ) {
        self.lastLight = lastLight
        self.problems = problems
        self.nextInterval = nextInterval
        self.slowedByGovernor = slowedByGovernor
        self.ownMemoryBytes = ownMemoryBytes
        self.ownProcessorPercentLastHour = ownProcessorPercentLastHour
        self.newStartupAlerted = newStartupAlerted
        self.sleepFindings = sleepFindings
        self.leftoverFindings = leftoverFindings
    }
}
