import Darwin
import Foundation
import MacStethoCollector
import MacStethoCore
import Synchronization

/// Takes light readings of the real Mac: counters only, never a list of processes. Checked by hand, never by tests.
public final class SystemLightSampler: LightSampling {
    private let previousTicks = Mutex<[UInt32]?>(nil)

    /// A sampler. Processor use needs two samples, so the first one has none.
    public init() {}

    /// One reading. Whatever cannot be read is left out.
    public func sample() async -> LightSample {
        let battery = PowerSource.battery()
        let disk = try? await SystemDiskSpaceReader().startupDiskSpace()
        let swap = try? MemoryStatistics.swap()
        let network = try? await SystemInterfaceTrafficReader().counters()
        return LightSample(
            takenAt: Date(), wholeMacPercent: processorPercent(),
            memoryUsedBytes: try? MemoryStatistics.usedBytes(),
            memoryTotalBytes: Int64(clamping: ProcessInfo.processInfo.physicalMemory), swapUsedBytes: swap?.used,
            pressureLevel: (try? MemoryStatistics.pressure()).map(Self.level), diskFreeBytes: disk?.freeBytes,
            diskTotalBytes: disk?.totalBytes, batteryPercent: battery.percent, onBattery: battery.onBattery,
            capacityPercent: SystemBatteryHealthReader.capacityPercent(),
            networkReceivedBytes: network?.receivedBytes, networkSentBytes: network?.sentBytes)
    }

    /// The memory check's own numbering of how hard memory is pressed.
    private static func level(_ pressure: MemoryPressure) -> Int {
        switch pressure {
        case .normal: 0
        case .warning: 1
        case .critical: 2
        }
    }

    /// Busy share of all cores since the last call, from the kernel's tick counters.
    private func processorPercent() -> Double? {
        guard let now = Self.ticks() else { return nil }
        let before = previousTicks.withLock { stored -> [UInt32]? in
            defer { stored = now }
            return stored
        }
        guard let before, before.count == now.count else { return nil }
        let changes = zip(now, before).map { Double($0 &- $1) }
        let total = changes.reduce(0, +)
        guard total > 0 else { return nil }
        // The ticks are user, system, idle, nice.
        return (changes[0] + changes[1] + changes[3]) / total * 100
    }

    private static func ticks() -> [UInt32]? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return [info.cpu_ticks.0, info.cpu_ticks.1, info.cpu_ticks.2, info.cpu_ticks.3]
    }
}
