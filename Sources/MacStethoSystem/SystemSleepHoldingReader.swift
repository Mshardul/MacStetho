import Foundation
import IOKit.pwr_mgt
import MacStethoCore

/// Reads what is keeping the Mac from idle sleep. Checked by hand, never by tests.
public struct SystemSleepHoldingReader: SleepHoldingReading {
    /// A reader of this Mac.
    public init() {}

    /// Holders now. Process numbers are used only to find names, then dropped.
    public func holders() async throws -> [SleepHolder] {
        var copied: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&copied) == kIOReturnSuccess,
            let raw = copied?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
        else { throw ReadError.unavailable }
        return raw.compactMap { pid, assertions in holder(pid: pid.int32Value, assertions: assertions) }
    }

    private func holder(pid: Int32, assertions: [[String: Any]]) -> SleepHolder? {
        let system = assertions.contains { on($0, "PreventUserIdleSystemSleep") }
        let display = assertions.contains { on($0, "PreventUserIdleDisplaySleep") }
        guard system || display else { return nil }
        let name = ProcessListing.executableName(pid) ?? "unknown"
        let owner = Self.ownerName(pid)
        return SleepHolder(
            name: name, ownerName: owner, holdsSystemSleep: system, holdsDisplaySleep: display)
    }

    private static func ownerName(_ pid: Int32) -> String? {
        let place = LibProc.executablePath(pid).flatMap(ExecutablePlace.init(path:))
        let owner = ProcessListing.owner(of: place, openApps: [])
        if case .app(let name, _) = owner { return name }
        return nil
    }

    private func on(_ assertion: [String: Any], _ type: String) -> Bool {
        (assertion[kIOPMAssertionTypeKey as String] as? String) == type
            && (assertion[kIOPMAssertionLevelKey as String] as? Int) == kIOPMAssertionLevelOn
    }
}
