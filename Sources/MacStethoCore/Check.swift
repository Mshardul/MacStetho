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
}

extension Check {
    /// Runs the check. A failure becomes "could not check".
    ///
    /// Always off the caller's actor: a slow check must never keep the engine from hearing Stop.
    @concurrent
    public func run() async -> CheckResult {
        CheckResult(checkID: id, area: area, outcome: await outcome())
    }

    private func outcome() async -> CheckOutcome {
        do {
            return .checked(judge(try await collect()))
        } catch ReadError.permissionDenied {
            return .couldNotCheck(.permissionDenied)
        } catch ReadError.unavailable {
            return .couldNotCheck(.unavailable)
        } catch {
            return .couldNotCheck(.failed)
        }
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
