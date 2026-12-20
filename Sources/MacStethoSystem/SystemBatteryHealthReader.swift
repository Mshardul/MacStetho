import Foundation
import IOKit
import IOKit.ps
import MacStethoCore

private struct PowerBits {
    var charge: Double?
    var power: BatteryPower?
    var charging: Bool?
    var health: BatteryHealthLevel?
    var condition: BatteryCondition?
}

/// Reads the built-in battery. Checked by hand, never by tests.
public struct SystemBatteryHealthReader: BatteryHealthReading {
    /// A reader of this Mac.
    public init() {}

    /// Capacity percent alone, for a saved history point.
    public static func capacityPercent() -> Double? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        return SystemBatteryHealthReader().capacity(service)
    }

    /// Health now. No `AppleSmartBattery` means this Mac has no battery.
    public func health() async throws -> BatteryHealth {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return .none }
        defer { IOObjectRelease(service) }
        let source = powerSource()
        return BatteryHealth(
            hasBattery: true, chargePercent: source.charge, power: source.power, isCharging: source.charging,
            capacityPercent: capacity(service), cycleCount: intProperty(service, "CycleCount"),
            health: source.health, condition: source.condition)
    }

    private func capacity(_ service: io_service_t) -> Double? {
        let design = nestedInt(service, "DesignCapacity")
        let full = nestedInt(service, "NominalChargeCapacity") ?? nestedInt(service, "AppleRawMaxCapacity")
        return BatteryCapacity.percent(design: design, full: full)
    }

    private func nestedInt(_ service: io_service_t, _ key: String) -> Int? {
        if let value = intProperty(service, key) { return value }
        if let data = dictProperty(service, "BatteryData"), let value = data[key] as? Int { return value }
        let pack = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBatteryPack"))
        guard pack != 0 else { return nil }
        defer { IOObjectRelease(pack) }
        if let value = intProperty(pack, key) { return value }
        return (dictProperty(pack, "BatteryData")?[key] as? Int)
    }

    private func powerSource() -> PowerBits {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return PowerBits() }
        for source in list {
            guard
                let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue()
                    as? [String: Any],
                description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
            else { continue }
            return describe(description)
        }
        return PowerBits()
    }

    private func describe(_ description: [String: Any]) -> PowerBits {
        let current = description[kIOPSCurrentCapacityKey] as? Double
        let full = description[kIOPSMaxCapacityKey] as? Double
        let charge = current.flatMap { value in full.flatMap { $0 == 0 ? nil : value / $0 * 100 } }
        let onBattery = (description[kIOPSPowerSourceStateKey] as? String) == kIOPSBatteryPowerValue
        let charging = description[kIOPSIsChargingKey] as? Bool
        return PowerBits(
            charge: charge, power: onBattery ? .battery : .adapter, charging: charging,
            health: healthLevel(description), condition: condition(description))
    }

    private func healthLevel(_ description: [String: Any]) -> BatteryHealthLevel? {
        switch description[kIOPSBatteryHealthKey] as? String {
        case kIOPSGoodValue: .good
        case kIOPSFairValue: .fair
        case kIOPSPoorValue: .poor
        default: nil
        }
    }

    private func condition(_ description: [String: Any]) -> BatteryCondition? {
        switch description[kIOPSBatteryHealthConditionKey] as? String {
        case nil: nil
        case "Check Battery": .checkBattery
        case "Permanent Battery Failure": .permanentFailure
        default: .good
        }
    }
}

private func intProperty(_ service: io_service_t, _ key: String) -> Int? {
    let value =
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
        .takeRetainedValue() as? NSNumber
    return value?.intValue
}

private func dictProperty(_ service: io_service_t, _ key: String) -> [String: Any]? {
    IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        as? [String: Any]
}
