import Darwin
import Foundation
import MacStethoCore

/// Reads processor energy per process. Checked by hand, never by tests.
public struct SystemEnergyRankingReader: EnergyRankingReading {
    /// A reader of this Mac.
    public init() {}

    /// One sample of processes this user can read.
    public func sample() async throws -> EnergySample {
        let entries = try ProcessListing.entries()
        let processes = entries.map { entry in
            EnergyProcess(
                id: entry.id, name: entry.name, ownerName: Self.ownerName(entry.owner),
                energyNanojoules: Self.energy(entry.id))
        }
        return EnergySample(processes: processes, takenAt: Date())
    }

    private static func ownerName(_ owner: OwnerApp) -> String? {
        if case .app(let name, _) = owner { return name }
        return nil
    }

    private static func energy(_ id: Int32) -> UInt64? {
        var info = rusage_info_v6()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(id, RUSAGE_INFO_V6, $0)
            }
        }
        return result == 0 ? info.ri_energy_nj : nil
    }
}
