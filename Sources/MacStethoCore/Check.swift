/// Why a reader could not give a check its facts.
public enum ReadError: Error {
    case permissionDenied, unavailable
}

/// One check: it collects facts, then judges them into findings with explanations and actions.
public protocol Check: Sendable {
    /// What the check reads.
    associatedtype Facts: Sendable

    /// Stable identity of the check.
    var id: String { get }
    /// The part of the Mac it looks at.
    var area: Area { get }

    /// Reads the facts through a reader.
    func collect() async throws -> Facts
    /// Turns facts into findings. Reads nothing.
    func judge(_ facts: Facts) -> [Finding]
    /// The numbers behind the facts, reported even when nothing is wrong. Reads nothing.
    func readings(_ facts: Facts) -> [Metric]
}

extension Check {
    /// No numbers, unless a check has some to show.
    public func readings(_ facts: Facts) -> [Metric] { [] }

    /// Runs the check. A failure becomes "could not check".
    ///
    /// Always off the caller's actor: a slow check must never keep the engine from hearing Stop.
    @concurrent
    public func run() async -> CheckResult {
        do {
            let facts = try await collect()
            return result(.checked(judge(facts)), readings: readings(facts))
        } catch ReadError.permissionDenied {
            return result(.couldNotCheck(.permissionDenied))
        } catch ReadError.unavailable {
            return result(.couldNotCheck(.unavailable))
        } catch {
            return result(.couldNotCheck(.failed))
        }
    }

    private func result(_ outcome: CheckOutcome, readings: [Metric] = []) -> CheckResult {
        CheckResult(checkID: id, area: area, outcome: outcome, readings: readings)
    }
}

/// Space on a disk.
public struct DiskSpace: Equatable, Sendable {
    /// Bytes that can still be used.
    public let freeBytes: Int64
    /// Size of the disk.
    public let totalBytes: Int64

    /// Space on a disk.
    public init(freeBytes: Int64, totalBytes: Int64) {
        self.freeBytes = freeBytes
        self.totalBytes = totalBytes
    }
}

/// Reads the startup disk.
public protocol DiskSpaceReading: Sendable {
    /// The free and total space of the startup disk.
    func startupDiskSpace() async throws -> DiskSpace
}
