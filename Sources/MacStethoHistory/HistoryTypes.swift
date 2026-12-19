import Foundation
import MacStethoCore

/// One number a check read, as saved in the history. A name alone repeats across checks, so the check comes too.
public struct HistoryReading: Codable, Equatable, Sendable {
    /// The check that read it.
    public let checkID: String
    /// What the number is (`Metric.name`).
    public let name: String
    /// The number itself.
    public let value: Double
    /// What the number counts.
    public let unit: MetricUnit

    /// One saved number.
    public init(checkID: String, name: String, value: Double, unit: MetricUnit) {
        self.checkID = checkID
        self.name = name
        self.value = value
        self.unit = unit
    }
}

/// One busy process, as saved in the history. Its name and start time tell it from every other process.
public struct HistoryProcess: Codable, Equatable, Sendable {
    /// The executable's name.
    public let name: String
    /// When it started. A restart is another process.
    public let startedAt: Date
    /// The app it belongs to, if any.
    public let ownerName: String?
    /// Processor use, as a percent of one core, if it was read.
    public let percent: Double?
    /// Memory it held, if it was read.
    public let bytes: Int64?
    /// A port it listens on, if any.
    public let port: Int?

    /// One saved process.
    public init(name: String, startedAt: Date, ownerName: String?, percent: Double?, bytes: Int64?, port: Int?) {
        self.name = name
        self.startedAt = startedAt
        self.ownerName = ownerName
        self.percent = percent
        self.bytes = bytes
        self.port = port
    }
}

/// What one completed checkup read.
public struct HistoryPoint: Codable, Equatable, Sendable {
    /// When the checkup ran.
    public let takenAt: Date
    /// The numbers, for each check that could read them.
    public let readings: [HistoryReading]
    /// The busiest processes.
    public let processes: [HistoryProcess]

    /// One saved checkup.
    public init(takenAt: Date, readings: [HistoryReading], processes: [HistoryProcess]) {
        self.takenAt = takenAt
        self.readings = readings
        self.processes = processes
    }

    /// The value of a reading, if the checkup read it.
    public func value(check: String, name: String) -> Double? {
        readings.first { $0.checkID == check && $0.name == name }?.value
    }
}
