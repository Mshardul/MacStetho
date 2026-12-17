import Darwin
import MacStethoCore

/// Whole-Mac memory figures from the kernel. Checked by hand, never by tests.
enum MemoryStatistics {
    private static let pressureName = "kern.memorystatus_vm_pressure_level"
    private static let swapName = "vm.swapusage"

    /// Memory in use: active, wired and compressed pages, in bytes.
    static func usedBytes() throws(ReadError) -> Int64 {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var pageSize: vm_size_t = 0
        guard host_page_size(host, &pageSize) == KERN_SUCCESS, pageSize > 0 else {
            throw .unavailable
        }
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { throw .unavailable }
        let pages = UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
        return Int64(clamping: pages * UInt64(pageSize))
    }

    /// Swap in use and swap that exists, in bytes.
    static func swap() throws(ReadError) -> (used: Int64, total: Int64) {
        let usage = try read(swapName, empty: xsw_usage())
        return (Int64(clamping: usage.xsu_used), Int64(clamping: usage.xsu_total))
    }

    /// The kernel's pressure level: 1 normal, 2 warning, 4 critical. Any other number cannot be told.
    static func pressure() throws(ReadError) -> MemoryPressure {
        switch try read(pressureName, empty: Int32(0)) {
        case 1: .normal
        case 2: .warning
        case 4: .critical
        default: throw .unavailable
        }
    }

    /// A fixed-size sysctl value. Fails when the kernel refuses or gives a different size.
    private static func read<Value: BitwiseCopyable>(_ name: String, empty: Value) throws(ReadError) -> Value {
        var value = empty
        var size = MemoryLayout<Value>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { throw ReadError.fromErrno() }
        guard size == MemoryLayout<Value>.size else { throw .unavailable }
        return value
    }
}
