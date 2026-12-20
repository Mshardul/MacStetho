import Darwin
import Foundation
import MacStethoCore

/// Disables or enables a user launch agent with `launchctl`. Checked by hand, never by tests.
///
/// It stops nothing that is running. The label is one separate argument, never run through a shell, and a label
/// with anything unusual in it is refused.
public struct SystemStartupSwitcher: StartupSwitching {
    /// A switch for this user's launch agents.
    public init() {}

    /// Disables (`isOn == false`) or enables the agent with this label. Throws `ReadError.unavailable` for a
    /// label that is refused or when `launchctl` fails.
    public func setOn(_ isOn: Bool, itemID: String) async throws {
        guard Self.isPlain(itemID) else { throw ReadError.unavailable }
        let process = Process()
        process.executableURL = URL(filePath: "/bin/launchctl")
        process.arguments = [isOn ? "enable" : "disable", "gui/\(getuid())/\(itemID)"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { throw ReadError.unavailable }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw ReadError.unavailable }
    }

    /// Letters, digits, `.`, `_` and `-` only, and not starting with `-`.
    static func isPlain(_ label: String) -> Bool {
        guard let first = label.first, first != "-" else { return false }
        return label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || ".-_".contains($0)) }
    }
}
