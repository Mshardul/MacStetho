import Foundation
import MacStethoCore
import MacStethoHistory

/// Makes the history point the collector saves. It uses the same reading keys as a checkup, so graphs stay
/// continuous. A value that was not read is left out, never stored as zero.
public enum BackgroundPoint {
    /// The point for a light sample and, if one was read, a process read. `nil` when nothing was read.
    public static func make(
        light: LightSample, processes: ProcessSamples?, takenAt: Date, processesPerPoint: Int,
        networkToday: WholeMacToday? = nil
    ) -> HistoryPoint? {
        var readings: [HistoryReading] = []
        func add(_ check: String, _ name: String, _ value: Double?, _ unit: MetricUnit) {
            guard let value else { return }
            readings.append(HistoryReading(checkID: check, name: name, value: value, unit: unit))
        }
        let last = processes?.samples.last
        add("processor", "wholeMacPercent", light.wholeMacPercent, .percent)
        add("processor", "busiestPercent", last?.map(\.processorPercent).max(), .percent)
        add("memory", "usedBytes", light.memoryUsedBytes.map(Double.init), .bytes)
        add("memory", "totalBytes", light.memoryTotalBytes.map(Double.init), .bytes)
        add("memory", "swapUsedBytes", light.swapUsedBytes.map(Double.init), .bytes)
        add("memory", "pressureLevel", light.pressureLevel.map(Double.init), .count)
        add("diskSpace", "freeBytes", light.diskFreeBytes.map(Double.init), .bytes)
        add("diskSpace", "totalBytes", light.diskTotalBytes.map(Double.init), .bytes)
        add("battery", "chargePercent", light.batteryPercent, .percent)
        add("battery", "capacityPercent", light.capacityPercent, .percent)
        add("network", "receivedTodayBytes", networkToday.map { Double($0.receivedBytes) }, .bytes)
        add("network", "sentTodayBytes", networkToday.map { Double($0.sentBytes) }, .bytes)
        add("network", "receiveRate", light.networkReceiveRate, .bytes)
        add("network", "sendRate", light.networkSendRate, .bytes)
        guard !readings.isEmpty else { return nil }
        return HistoryPoint(
            takenAt: takenAt, readings: readings, processes: busiest(last ?? [], count: processesPerPoint))
    }

    /// The busiest processes, by memory and then by processor.
    private static func busiest(_ list: [ProcessReading], count: Int) -> [HistoryProcess] {
        let sorted = list.sorted { left, right in
            (left.memoryBytes, left.processorPercent) > (right.memoryBytes, right.processorPercent)
        }
        return sorted.prefix(count).map { process in
            var owner: String?
            if case .app(let name, _) = process.owner { owner = name }
            return HistoryProcess(
                name: process.name, startedAt: process.startedAt, ownerName: owner,
                percent: process.processorPercent, bytes: process.memoryBytes, port: process.listeningPorts.first)
        }
    }
}
