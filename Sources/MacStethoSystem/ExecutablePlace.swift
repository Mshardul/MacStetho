import Darwin

/// What an executable's path says about it: its name, its app and whether it is part of macOS.
///
/// Built and dropped inside the process listing. Only the name, app name and flags reach a `ProcessReading`.
struct ExecutablePlace {
    /// Where an executable sits relative to an app bundle.
    enum AppPlace {
        /// Not inside any app bundle.
        case outside
        /// A program the app runs: its main program or a helper. `bundleKey` only matches processes of one app.
        case helper(bundleKey: String, appName: String)
        /// Inside a bundle but not where an app keeps what it runs, such as a tool in `Contents/Developer`.
        case unclear
    }

    /// Folders that only macOS itself installs into. `/usr/local/` is the user's, so it is left out.
    private static let systemFolders = ["/System/", "/usr/", "/bin/", "/sbin/", "/Library/Apple/"]
    private static let userFolder = "/usr/local/"
    /// Folders under `Contents` where an app keeps programs it starts itself.
    private static let helperFolders: Set<Substring> = ["MacOS", "Frameworks", "XPCServices", "Helpers"]
    /// macOS gives its own service accounts numbers below this; people's accounts start at 501.
    private static let firstPersonUserID: uid_t = 500

    /// The executable's file name.
    let name: String
    /// Whether the executable lives where only macOS installs.
    let isSystem: Bool
    /// Its app, if any, as far as the path tells.
    let app: AppPlace
    /// The outermost bundle, when this is that app's own main program, directly in `Contents/MacOS`.
    let mainProgramOf: String?

    /// What `path` says. Nil when it has no file name.
    init?(path: String) {
        let parts = path.split(separator: "/")
        guard let last = parts.last else { return nil }
        name = String(last)
        isSystem = Self.systemFolders.contains { path.hasPrefix($0) } && !path.hasPrefix(Self.userFolder)
        guard let index = parts.firstIndex(where: { $0.hasSuffix(".app") && $0.count > 4 }) else {
            app = .outside
            mainProgramOf = nil
            return
        }
        let key = parts[...index].joined(separator: "/")
        let inside = Array(parts[(index + 1)...])
        app = Self.isHelper(inside) ? .helper(bundleKey: key, appName: String(parts[index].dropLast(4))) : .unclear
        mainProgramOf = inside.count == 3 && inside[0] == "Contents" && inside[1] == "MacOS" ? key : nil
    }

    /// The rule when the path cannot be read: service accounts are macOS, people's accounts are not.
    static func isSystem(userID: uid_t) -> Bool {
        userID < firstPersonUserID
    }

    /// Whether the parts after the outer `.app` are a place an app keeps programs it runs:
    /// `Contents/MacOS`, `Frameworks`, `XPCServices`, `Helpers`, `Library/LoginItems`, or a nested app or service.
    private static func isHelper(_ inside: [Substring]) -> Bool {
        guard inside.count >= 3, inside[0] == "Contents" else { return false }
        if helperFolders.contains(inside[1]) { return true }
        if inside[1] == "Library", inside[2] == "LoginItems" { return true }
        return inside.dropLast().contains { $0.hasSuffix(".app") || $0.hasSuffix(".xpc") }
    }
}
