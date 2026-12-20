import MacStethoCore

/// The words of the Startup page, in the doctor's voice. Fixed by the design; none is built from text read off the Mac
/// except the name of an item.
enum StartupWords {
    static let unknown = "I do not know this one."
    static let programMissing = "its program is not on this Mac"
    static let lose =
        "It will not start by itself next time. Anything that relies on it stops working until you switch it back on."
    static let instructions = "Open System Settings, then General, then Login Items. Changing it needs your password."
    static let loginItemsNote = "Login items added in System Settings by other apps are not shown here."
    static let nothingFound = "I found nothing that starts on its own in the folders I look in."
    static let notShown = "not shown"
    static let notRunning = "not running"
    static let stillRuns = "It still runs until you restart or quit it. Flip the switch to undo."

    /// Who it starts for, to follow "starts": "for you", "for every user" or "with the Mac".
    static func startsFor(_ source: StartupSource) -> String {
        switch source {
        case .user: "for you"
        case .allUsers: "for every user"
        case .system: "with the Mac"
        }
    }

    /// "I could not switch it off. Nothing was changed."
    static func switchFailed(turningOn: Bool) -> String {
        "I could not switch it \(turningOn ? "on" : "off"). Nothing was changed."
    }

    static func unreadable(_ count: Int) -> String {
        "\(count) file\(count == 1 ? "" : "s") I could not read."
    }

    static func couldNotCheck(permission: Bool) -> String {
        permission
            ? "I am not allowed to read the folders that start things on their own. Allow access, then check again."
            : "I could not read what starts on its own. Try again."
    }
}
