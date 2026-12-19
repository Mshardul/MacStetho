/// Whether the app starts when the user logs in, as the screens need to say it.
public enum LoginState: Equatable, Sendable {
    /// It starts at login.
    case enabled
    /// It does not.
    case off
    /// It was asked to, but macOS wants the user to allow it in System Settings.
    case needsApproval
}

/// What the app may do about the login item. The app gives the real one, a test gives a made-up one.
public protocol LoginControlling: Sendable {
    /// How it stands now.
    var state: LoginState { get }
    /// Turns starting at login on or off. Throws if macOS refuses.
    func set(_ isOn: Bool) throws
}

/// Whether macOS lets the app show notifications.
public enum AlertPermission: Equatable, Sendable {
    /// The user has not been asked.
    case notAsked
    /// Notifications are allowed.
    case allowed
    /// They were refused.
    case refused
}

/// What the app may do about notification permission.
public protocol AlertPermissionControlling: Sendable {
    /// How it stands now.
    func current() async -> AlertPermission
    /// Asks macOS. Called only after the user said yes in the app.
    func request() async -> AlertPermission
}

/// The three switches of the first-run dialog.
public enum OnboardingSwitch: Equatable, Sendable, CaseIterable {
    case monitoring, login, alerts
}

/// The one-time dialogs shown when the window closes.
public enum CloseDialog: Equatable, Sendable {
    /// "I stay in the menu bar", when the app starts at login.
    case staysInMenuBar
    /// "Keep checking after a restart?", when it does not.
    case askLogin
}
