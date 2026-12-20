import Foundation
import IOKit
import MacStethoCore

/// Reads Bluetooth devices that publish a battery percent. Checked by hand, never by tests.
public struct SystemBluetoothBatteryReader: BluetoothBatteryReading {
    /// A reader of this Mac.
    public init() {}

    /// Devices now. Addresses are used only while matching, then dropped.
    public func devices() async throws -> [BluetoothDevice] {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("AppleDeviceManagementHIDEventService")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            throw ReadError.unavailable
        }
        defer { IOObjectRelease(iterator) }
        var found: [BluetoothDevice] = []
        var service = IOIteratorNext(iterator)
        while service != 0 {
            if let device = device(service) { found.append(device) }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        return found
    }

    private func device(_ service: io_service_t) -> BluetoothDevice? {
        let name =
            stringProperty(service, "Product") ?? stringProperty(service, "DeviceName")
            ?? stringProperty(service, "USB Product Name")
        guard let name, !name.isEmpty else { return nil }
        guard IORegistryEntryCreateCFProperty(service, "BatteryPercent" as CFString, kCFAllocatorDefault, 0) != nil
        else { return nil }
        return BluetoothDevice(name: name, percent: intProperty(service, "BatteryPercent"))
    }
}

private func stringProperty(_ service: io_service_t, _ key: String) -> String? {
    IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
}

private func intProperty(_ service: io_service_t, _ key: String) -> Int? {
    let value =
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
        .takeRetainedValue() as? NSNumber
    return value?.intValue
}
