import Foundation
import IOKit.ps

/// What the Mac's power sources say. Checked by hand, never by tests.
enum PowerSource {
    /// The built-in battery's charge in percent and whether the Mac runs on it, each nil if it cannot be told.
    /// A Mac with no battery has no charge, and is not on battery.
    static func battery() -> (percent: Double?, onBattery: Bool?) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return (nil, nil) }
        for source in list {
            guard
                let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue()
                    as? [String: Any],
                description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
            else { continue }
            let current = description[kIOPSCurrentCapacityKey] as? Double
            let full = description[kIOPSMaxCapacityKey] as? Double
            let percent = current.flatMap { charge in full.flatMap { $0 == 0 ? nil : charge / $0 * 100 } }
            let onBattery = (description[kIOPSPowerSourceStateKey] as? String).map { $0 == kIOPSBatteryPowerValue }
            return (percent, onBattery)
        }
        return (nil, false)
    }
}

/// How the Mac is powered now, for choosing how often to sample.
public struct PowerState: Equatable, Sendable {
    /// The Mac runs on battery.
    public let onBattery: Bool
    /// Low Power Mode is on.
    public let lowPowerMode: Bool
    /// The Mac is under serious thermal pressure.
    public let thermalPressure: Bool
}

/// Reads how the Mac is powered. Checked by hand, never by tests.
public struct PowerReader: Sendable {
    /// A reader of this Mac's power state.
    public init() {}

    /// The state now.
    public func current() -> PowerState {
        let process = ProcessInfo.processInfo
        return PowerState(
            onBattery: PowerSource.battery().onBattery ?? false, lowPowerMode: process.isLowPowerModeEnabled,
            thermalPressure: process.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue)
    }
}
