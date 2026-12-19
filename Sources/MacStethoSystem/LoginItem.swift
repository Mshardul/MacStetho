import ServiceManagement

/// Whether the app starts when the user logs in.
public enum LoginStatus: Equatable, Sendable {
    /// It starts at login.
    case enabled
    /// It does not.
    case off
    /// It was asked to, but macOS wants the user to allow it in System Settings.
    case needsApproval
}

/// The app's login item. Checked by hand, never by tests.
public struct LoginItem: Sendable {
    /// The login item of this app.
    public init() {}

    /// How it stands now.
    public var status: LoginStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .needsApproval
        default: .off
        }
    }

    /// Starts the app at login. macOS may ask the user to approve it.
    public func register() throws {
        try SMAppService.mainApp.register()
    }

    /// Stops starting the app at login.
    public func unregister() throws {
        try SMAppService.mainApp.unregister()
    }
}
