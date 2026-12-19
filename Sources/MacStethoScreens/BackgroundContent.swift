import MacStethoCollector

/// The first-run dialog: three switches, nothing on until the user presses Continue.
public struct OnboardingContent: Equatable, Sendable {
    /// One switch.
    public struct Row: Equatable, Sendable {
        /// Which switch.
        public let switchID: OnboardingSwitch
        /// Its title.
        public let name: String
        /// One line under it.
        public let note: String
        /// Whether it is on.
        public let isOn: Bool
    }

    /// The heading.
    public let title = "How should I care for your Mac?"
    /// What I read, and where to change it later.
    public let text =
        "I only read numbers such as processor and memory use. Nothing leaves your Mac. "
        + "Switch on what you want; you can change every one in Settings."
    /// The switches.
    public let rows: [Row]

    /// The dialog with each switch as the draft has it.
    public init(draft: [OnboardingSwitch: Bool]) {
        rows = [
            Row(
                switchID: .monitoring, name: "Check from the menu bar",
                note: "Keeps checking when the window is closed.", isOn: draft[.monitoring] ?? false),
            Row(
                switchID: .login, name: "Open MacStetho at login",
                note: "Starts the menu bar item when your Mac starts.", isOn: draft[.login] ?? false),
            Row(
                switchID: .alerts, name: "Tell me about serious problems",
                note: "Only for problems that last. macOS asks you first.",
                isOn: draft[.alerts] ?? false),
        ]
    }
}

/// What the window shows about checking in the background: Settings rows and the one-time dialogs.
public struct BackgroundContent: Equatable, Sendable {
    /// One kind of alert and its switch.
    public struct AlertRow: Equatable, Sendable {
        /// The kind, or nil for one that is not built yet.
        public let kind: Problem.Kind?
        /// The title.
        public let name: String
        /// One line under it.
        public let note: String
        /// Whether its switch is on.
        public let isOn: Bool
        /// Whether it can be switched. A kind with no source yet says "Not built yet" instead.
        public var isBuilt: Bool { kind != nil }

        /// A row.
        public init(kind: Problem.Kind?, name: String, note: String, isOn: Bool) {
            self.kind = kind
            self.name = name
            self.note = note
            self.isOn = isOn
        }
    }

    /// The choice to mute the alert for the process shown on the Processor page, when it is a problem now.
    public struct MuteOffer: Equatable, Sendable {
        /// The problem's id.
        public let id: String
        /// The process's name.
        public let name: String
        /// Whether it is muted already, so the page offers Undo instead.
        public let isMuted: Bool
        /// What the page says once it is muted.
        public var mutedMessage: String { "I will not alert you about \(name) until tomorrow." }

        /// An offer.
        public init(id: String, name: String, isMuted: Bool) {
            self.id = id
            self.name = name
            self.isMuted = isMuted
        }
    }

    /// A problem muted for today.
    public struct MutedRow: Equatable, Sendable {
        /// The problem's id.
        public let id: String
        /// What it is.
        public let name: String

        /// A row.
        public init(id: String, name: String) {
            self.id = id
            self.name = name
        }
    }

    /// Whether the collector does its background work.
    public let monitoring: Bool
    /// Whether the app starts at login.
    public let login: LoginState
    /// Whether macOS lets the app show notifications.
    public let permission: AlertPermission
    /// The four kinds of alert.
    public let alertRows: [AlertRow]
    /// Problems muted for today.
    public let muted: [MutedRow]
    /// The first-run dialog, until it is answered.
    public let onboarding: OnboardingContent?
    /// The one-time dialog asked as the window closes.
    public let closeDialog: CloseDialog?
    /// Whether to ask "May I speak up?".
    public let asksAboutAlerts: Bool
    /// The mute choice for the process picked on the Processor page, or nil.
    public var muteOffer: MuteOffer?
    /// Whether the menu bar icon is grey.
    public var greyIcon = false
    /// The words to say when starting at login is blocked, or nil.
    public var loginMessage: String? {
        login == .needsApproval ? "macOS is not letting MacStetho open at login." : nil
    }
    /// The words to say when notifications are refused, or nil.
    public var alertsMessage: String? {
        permission == .refused ? "macOS is not letting MacStetho show notifications." : nil
    }

    /// What the window shows, from its parts.
    public init(
        monitoring: Bool = false, login: LoginState = .off, permission: AlertPermission = .notAsked,
        alertRows: [AlertRow] = [], muted: [MutedRow] = [], onboarding: OnboardingContent? = nil,
        closeDialog: CloseDialog? = nil, asksAboutAlerts: Bool = false, muteOffer: MuteOffer? = nil,
        greyIcon: Bool = false
    ) {
        self.greyIcon = greyIcon
        self.monitoring = monitoring
        self.login = login
        self.permission = permission
        self.alertRows = alertRows
        self.muted = muted
        self.onboarding = onboarding
        self.closeDialog = closeDialog
        self.asksAboutAlerts = asksAboutAlerts
        self.muteOffer = muteOffer
    }

    /// Nothing about the background is shown, as before the model is attached.
    public static let off = BackgroundContent(
        monitoring: false, login: .off, permission: .notAsked, alertRows: [], muted: [], onboarding: nil,
        closeDialog: nil, asksAboutAlerts: false)
}
