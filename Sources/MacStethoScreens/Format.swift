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

    /// Bytes as GB with one decimal, counted as 1,000,000,000 bytes, as "4.1".
    static func decimalGigabytes(_ bytes: Double) -> String {
        String(format: "%.1f", bytes / bytesPerGigabyte)
    }

    /// A rate as MB/s with one decimal, counted as 1,000,000 bytes, as "2.4".
    static func megabytesPerSecond(_ bytesPerSecond: Double) -> String {
        String(format: "%.1f", bytesPerSecond / 1_000_000)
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

    /// Memory bytes as whole GB of 1,073,741,824 bytes. Rounding down, less than one is not said as none.
    static func memoryGigabytes(_ bytes: Double, _ rule: FloatingPointRoundingRule) -> String {
        let amount = (bytes / bytesPerMemoryGigabyte).rounded(rule)
        return rule == .down && amount < 1 ? "Less than 1" : whole(amount)
    }

    /// Memory bytes in GB with one decimal, as "1.8". Under 100 MB it is said in MB, so it is never "0.0".
    static func memoryAmount(_ bytes: Double) -> String {
        let megabytes = bytes / 1_048_576
        if megabytes < 100 { return "\(whole(megabytes.rounded())) MB" }
        return "\(String(format: "%.1f", bytes / bytesPerMemoryGigabyte)) GB"
    }

    /// Memory in use of the installed memory, as "6.3 of 8 GB used".
    static func memoryUsed(used: Double, total: Double) -> String {
        let amount = String(format: "%.1f", used / bytesPerMemoryGigabyte)
        return "\(amount) of \(whole((total / bytesPerMemoryGigabyte).rounded())) GB used"
    }

    /// How long a process has run, as "3 days", "1 day" or "less than a day".
    static func days(seconds: Double) -> String {
        let count = Int(max(seconds, 0) / 86_400)
        return count < 1 ? "less than a day" : count == 1 ? "1 day" : "\(count) days"
    }

    /// The numbers of a finding on the Treat page, as short words. Empty when there is nothing to say.
    static func summary(of metrics: [Metric]) -> String {
        if let share = metrics.first(where: { $0.name == "processorPercent" }) {
            return "\(percent(share.value)) of one core"
        }
        if let swap = metrics.first(where: { $0.name == "swapUsedBytes" }) {
            return "\(memoryAmount(swap.value)) moved to disk"
        }
        if let held = metrics.first(where: { $0.name == "memoryBytes" }) {
            return "\(memoryAmount(held.value)) held"
        }
        if let pressure = metrics.first(where: { $0.name == "pressureLevel" }), pressure.value >= 1 {
            return pressure.value >= 2 ? "Memory is very tight" : "Memory is getting tight"
        }
        return ""
    }

    /// A count with thousands marked, as "1,340", the same on every Mac.
    static func count(_ value: Int) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US")))
    }

    /// A percent as a whole number with its sign.
    static func percent(_ value: Double) -> String {
        "\(whole(value.rounded()))%"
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
