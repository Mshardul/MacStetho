import Foundation
import MacStethoCore

/// The words of the Network page, the panel row and the amounts they share.
enum NetworkWords {
    static let heading = "Using the network today"
    static let privacy =
        "I only count bytes and show addresses. I never look up who they belong to, and nothing leaves this Mac."
    static let noTraffic = "I have recorded no network use today."
    static let incomplete = "This day's count is incomplete."
    static let monitoringOff = "Monitoring is off, so this day's count may be incomplete."
    static let unchanged = "Nothing was changed."

    static func title(receive: Double?, send: Double?, failed: Bool) -> String {
        if failed { return "Network: could not check" }
        guard let receive, let send else { return "Network" }
        return "Network: \(rate(receive)) down, \(rate(send)) up"
    }

    static func subtitle(today: UInt64?, incomplete: Bool, failed: Bool) -> String {
        if failed { return unchanged }
        guard let today else { return "Not checked yet." }
        let amount = bytes(today)
        if incomplete { return "\(amount) today so far. \(Self.incomplete)" }
        if today == 0 { return "0 bytes today." }
        return "\(amount) today."
    }

    static func rate(_ bytesPerSecond: Double) -> String {
        "\(Format.megabytesPerSecond(bytesPerSecond)) MB/s"
    }

    static func downRate(_ bytesPerSecond: Double) -> String {
        "\(rate(bytesPerSecond)) down"
    }

    static func bytes(_ value: UInt64) -> String {
        if value >= 1_000_000_000 { return "\(Format.decimalGigabytes(Double(value))) GB" }
        if value >= 1_000_000 { return "\(Int((Double(value) / 1_000_000).rounded())) MB" }
        return "\(value) bytes"
    }

    static func about(_ value: UInt64) -> String { "about \(bytes(value))" }

    static func couldNotRead(permission: Bool) -> String {
        permission
            ? "I am not allowed to read network traffic. Allow access, then check again."
            : "I could not read network traffic. Try again."
    }

    static func splitNote(open: UInt64, closed: UInt64) -> String {
        "\(about(open)) while open, \(about(closed)) while closed"
    }
}
