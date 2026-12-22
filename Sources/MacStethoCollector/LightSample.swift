import Foundation

/// One cheap reading of the Mac: counters only, never a list of processes. A value that could not be read is nil.
public struct LightSample: Equatable, Sendable {
    /// When it was taken.
    public let takenAt: Date
    /// Processor use of the whole Mac, in percent of all cores.
    public let wholeMacPercent: Double?
    /// Memory in use.
    public let memoryUsedBytes: Int64?
    /// Installed memory.
    public let memoryTotalBytes: Int64?
    /// Swap in use.
    public let swapUsedBytes: Int64?
    /// How hard memory is pressed, as the memory check numbers it.
    public let pressureLevel: Int?
    /// Free space on the startup disk.
    public let diskFreeBytes: Int64?
    /// Size of the startup disk.
    public let diskTotalBytes: Int64?
    /// Battery charge in percent, if the Mac has a battery.
    public let batteryPercent: Double?
    /// Whether the Mac runs on battery.
    public let onBattery: Bool?
    /// Capacity compared with when new, in percent, if it was read.
    public let capacityPercent: Double?
    /// Whole-Mac bytes received, as a counter. Nil when unread.
    public let networkReceivedBytes: UInt64?
    /// Whole-Mac bytes sent, as a counter. Nil when unread.
    public let networkSentBytes: UInt64?
    /// Live receive rate, in bytes per second. Nil on the first sample after launch or wake, or when unread.
    public let networkReceiveRate: Double?
    /// Live send rate, in bytes per second. Nil on the first sample after launch or wake, or when unread.
    public let networkSendRate: Double?

    /// A reading. Anything not given is "could not read".
    public init(
        takenAt: Date, wholeMacPercent: Double? = nil, memoryUsedBytes: Int64? = nil, memoryTotalBytes: Int64? = nil,
        swapUsedBytes: Int64? = nil, pressureLevel: Int? = nil, diskFreeBytes: Int64? = nil,
        diskTotalBytes: Int64? = nil, batteryPercent: Double? = nil, onBattery: Bool? = nil,
        capacityPercent: Double? = nil, networkReceivedBytes: UInt64? = nil, networkSentBytes: UInt64? = nil,
        networkReceiveRate: Double? = nil, networkSendRate: Double? = nil
    ) {
        self.takenAt = takenAt
        self.wholeMacPercent = wholeMacPercent
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryTotalBytes = memoryTotalBytes
        self.swapUsedBytes = swapUsedBytes
        self.pressureLevel = pressureLevel
        self.diskFreeBytes = diskFreeBytes
        self.diskTotalBytes = diskTotalBytes
        self.batteryPercent = batteryPercent
        self.onBattery = onBattery
        self.capacityPercent = capacityPercent
        self.networkReceivedBytes = networkReceivedBytes
        self.networkSentBytes = networkSentBytes
        self.networkReceiveRate = networkReceiveRate
        self.networkSendRate = networkSendRate
    }

    /// The same reading, stamped with the collector's own clock, so one timeline serves the whole loop.
    public func at(_ date: Date) -> LightSample {
        LightSample(
            takenAt: date, wholeMacPercent: wholeMacPercent, memoryUsedBytes: memoryUsedBytes,
            memoryTotalBytes: memoryTotalBytes, swapUsedBytes: swapUsedBytes, pressureLevel: pressureLevel,
            diskFreeBytes: diskFreeBytes, diskTotalBytes: diskTotalBytes, batteryPercent: batteryPercent,
            onBattery: onBattery, capacityPercent: capacityPercent, networkReceivedBytes: networkReceivedBytes,
            networkSentBytes: networkSentBytes, networkReceiveRate: networkReceiveRate,
            networkSendRate: networkSendRate)
    }

    /// The same counters, with the live rates filled in from the previous sample.
    public func withNetworkRates(receive: Double?, send: Double?) -> LightSample {
        LightSample(
            takenAt: takenAt, wholeMacPercent: wholeMacPercent, memoryUsedBytes: memoryUsedBytes,
            memoryTotalBytes: memoryTotalBytes, swapUsedBytes: swapUsedBytes, pressureLevel: pressureLevel,
            diskFreeBytes: diskFreeBytes, diskTotalBytes: diskTotalBytes, batteryPercent: batteryPercent,
            onBattery: onBattery, capacityPercent: capacityPercent, networkReceivedBytes: networkReceivedBytes,
            networkSentBytes: networkSentBytes, networkReceiveRate: receive, networkSendRate: send)
    }
}

/// Takes a light sample of the Mac.
public protocol LightSampling: Sendable {
    /// One reading, now.
    func sample() async -> LightSample
}

/// What the collector needs to know to choose how often to sample.
public struct CollectorContext: Equatable, Sendable {
    /// The Mac runs on battery.
    public var onBattery: Bool
    /// Low Power Mode is on.
    public var lowPowerMode: Bool
    /// The Mac is under thermal pressure.
    public var thermalPressure: Bool
    /// The Mac is asleep or the display is off.
    public var asleep: Bool
    /// The menu bar panel is open.
    public var panelOpen: Bool
    /// The window shows a page with a list of processes.
    public var windowOnProcessPage: Bool
    /// Whether the collector does its background work: judging, alerts and saving points. Off, it only takes
    /// readings for the panel or window that is open.
    public var recording: Bool

    /// A context. Nothing is on unless said, except recording.
    public init(
        onBattery: Bool = false, lowPowerMode: Bool = false, thermalPressure: Bool = false, asleep: Bool = false,
        panelOpen: Bool = false, windowOnProcessPage: Bool = false, recording: Bool = true
    ) {
        self.recording = recording
        self.onBattery = onBattery
        self.lowPowerMode = lowPowerMode
        self.thermalPressure = thermalPressure
        self.asleep = asleep
        self.panelOpen = panelOpen
        self.windowOnProcessPage = windowOnProcessPage
    }
}
