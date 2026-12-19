import Darwin
import Foundation
import MacStethoCollector

/// Reads what MacStetho itself costs the real Mac. It describes the app only. Checked by hand, never by tests.
public struct SystemOwnCost: OwnCostReader {
    /// A reader of the app's own cost.
    public init() {}

    /// The memory the app holds and the processor time it has used since it started.
    public func read() -> OwnCost {
        OwnCost(residentBytes: footprint(), processorSeconds: processorSeconds())
    }

    private func footprint() -> Int64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(clamping: info.phys_footprint) : 0
    }

    private func processorSeconds() -> Double {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return 0 }
        func seconds(_ time: timeval) -> Double { Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }
}
