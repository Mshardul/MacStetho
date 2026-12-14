import Foundation
import MacStethoCore

/// Numbers as the screens say them.
public enum Format {
    private static let bytesPerGigabyte = 1_000_000_000.0
    private static let bytesPerMemoryGigabyte = 1_073_741_824.0

    /// Free and total disk space in whole GB. Free rounds down, so it is never overstated.
    public static func diskSpace(freeBytes: Double, totalBytes: Double) -> String {
        let free = (freeBytes / bytesPerGigabyte).rounded(.down)
        let total = (totalBytes / bytesPerGigabyte).rounded()
        let amount = free < 1 ? "Less than 1" : whole(free)
        return "\(amount) GB free of \(whole(total))"
    }

    /// How long ago the checkup ended. A clock moved back reads as just now.
    public static func checkedAgo(seconds: TimeInterval) -> String {
        if seconds < 60 { return "Checked just now." }
        if seconds < 3600 { return ago(seconds / 60, "minute") }
        if seconds < 86_400 { return ago(seconds / 3600, "hour") }
        return ago(seconds / 86_400, "day")
    }

    /// The chip and memory size, as in "M1, 8 GB."
    public static func machine(_ machine: Machine) -> String {
        let chip = machine.chip.replacingOccurrences(of: "Apple ", with: "")
        let memory = (Double(machine.memoryBytes) / bytesPerMemoryGigabyte).rounded()
        return "\(chip), \(whole(memory)) GB."
    }

    private static func ago(_ amount: Double, _ unit: String) -> String {
        let count = amount.rounded(.down)
        return "Checked \(whole(count)) \(unit)\(count == 1 ? "" : "s") ago."
    }

    private static func whole(_ value: Double) -> String {
        String(format: "%.0f", value)
    }
}
