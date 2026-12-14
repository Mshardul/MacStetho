import Foundation
import MacStethoCore

/// Numbers as the screens say them.
public enum Format {
    private static let bytesPerGigabyte = 1_000_000_000.0
    private static let bytesPerMemoryGigabyte = 1_073_741_824.0

    /// Free and total disk space in whole GB. Free rounds down, so it is never overstated.
    public static func diskSpace(freeBytes: Double, totalBytes: Double) -> String {
        "\(gigabytes(freeBytes, .down)) GB free of \(gigabytes(totalBytes, .toNearestOrAwayFromZero))"
    }

    /// Bytes as whole GB. Rounding down, less than one is not said as none.
    static func gigabytes(_ bytes: Double, _ rule: FloatingPointRoundingRule) -> String {
        let amount = (bytes / bytesPerGigabyte).rounded(rule)
        return rule == .down && amount < 1 ? "Less than 1" : whole(amount)
    }

    /// Installed memory in whole GB, counted as memory is.
    static func memoryGigabytes(_ bytes: Int64) -> String {
        whole((Double(bytes) / bytesPerMemoryGigabyte).rounded())
    }

    /// A date written the same way on every Mac.
    static func date(_ date: Date, _ pattern: String, in timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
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
        return "\(chip), \(memoryGigabytes(machine.memoryBytes)) GB."
    }

    private static func ago(_ amount: Double, _ unit: String) -> String {
        let count = amount.rounded(.down)
        return "Checked \(whole(count)) \(unit)\(count == 1 ? "" : "s") ago."
    }

    private static func whole(_ value: Double) -> String {
        String(format: "%.0f", value)
    }
}
