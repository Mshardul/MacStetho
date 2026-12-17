import Foundation
import MacStethoCore

/// Samples the real process list. Checked by hand, never by tests.
public struct SystemProcessSampler: ProcessSampling {
    /// A sampler of this Mac's processes.
    public init() {}

    /// `count` samples, `spacing` apart, of the 40 busiest processes.
    ///
    /// Each sample's share is the processor time used since the snapshot before it, so one extra snapshot is
    /// taken first as a baseline. Stop is heard between snapshots. A failed read throws `ReadError`;
    /// cancellation ends sampling with `CancellationError`.
    public func sample(count: Int, spacing: Duration) async throws -> ProcessSamples {
        guard count > 0 else { throw ReadError.unavailable }
        let clock = ContinuousClock()
        var previous = try ProcessListing.snapshot()
        var previousInstant = clock.now
        var previousDate = Date()
        var samples: [[ProcessShare]] = []
        for _ in 0..<count {
            try Task.checkCancellation()
            try await Task.sleep(for: spacing)
            try Task.checkCancellation()
            let current = try ProcessListing.snapshot()
            let instant = clock.now
            let seconds = Self.seconds(instant - previousInstant)
            samples.append(
                ProcessorShare.shares(from: previous, to: current, seconds: seconds, earlierTakenAt: previousDate))
            previous = current
            previousInstant = instant
            previousDate = Date()
        }
        return ProcessSamples(
            samples: ProcessorShare.busiest(samples, limit: ProcessListing.mostProcesses),
            coreCount: ProcessInfo.processInfo.activeProcessorCount, takenAt: Date())
    }

    private static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}
