/// The words of the one-time dialogs and the Settings rows about checking in the background.
extension CloseDialog {
    /// The heading.
    public var title: String {
        switch self {
        case .staysInMenuBar: "I stay in the menu bar"
        case .askLogin: "Keep checking after a restart?"
        }
    }

    /// What it means.
    public var text: String {
        switch self {
        case .staysInMenuBar:
            "Closing the window does not quit me. I keep checking quietly. "
                + "Quit me from the panel when you want me to stop."
        case .askLogin:
            "Closing the window does not quit me. But without starting at login I stop when your Mac restarts."
        }
    }

    /// The main answer, rightmost.
    public var confirm: String {
        switch self {
        case .staysInMenuBar: "Got it"
        case .askLogin: "Start at login"
        }
    }

    /// The other answer: quitting, or leaving it.
    public var cancel: String {
        switch self {
        case .staysInMenuBar: "Quit MacStetho"
        case .askLogin: "Not now"
        }
    }
}

extension OnboardingContent {
    /// The main button.
    public var confirm: String { "Continue" }
    /// The other button.
    public var skip: String { "Skip all" }
}

extension BackgroundContent {
    /// The question asked once, at the first serious problem.
    public struct AlertsAsk: Equatable, Sendable {
        /// The heading.
        public let title = "May I speak up?"
        /// What it means.
        public let text =
            "A serious problem came up and I could not tell you. I only alert you about serious problems that "
            + "last. Each kind has its own switch in Settings."
        /// The main answer.
        public let confirm = "Allow alerts"
        /// The other answer.
        public let cancel = "Not now"
    }

    /// The question about alerts, when it is asked.
    public var alertsAsk: AlertsAsk? { asksAboutAlerts ? AlertsAsk() : nil }

    /// What the Settings switches for checking in the background say.
    public var generalRows: [GeneralRow] {
        [
            GeneralRow(
                id: .monitoring, title: "Check in the background", note: "Needed for history and alerts.",
                isOn: monitoring),
            GeneralRow(
                id: .login, title: "Open MacStetho at login", note: "Starts the menu bar item when your Mac starts.",
                isOn: login == .enabled),
        ]
    }

    /// One switch under Settings > General.
    public struct GeneralRow: Equatable, Sendable {
        /// Which choice it is.
        public let id: OnboardingSwitch
        /// The title.
        public let title: String
        /// One line under it.
        public let note: String
        /// Whether it is on.
        public let isOn: Bool
    }

    /// What the doctor says beside the General tab, when the background needs a word, or nil.
    public var generalSpeech: Speech? {
        if loginMessage != nil {
            return Speech(
                headline: "I cannot start myself", body: "Until you allow it, I check only while I am running.")
        }
        if !monitoring {
            return Speech(
                headline: "Not checking",
                body: "I check only while my window or panel is open. History and alerts are paused.")
        }
        return nil
    }

    /// What the doctor says beside the Alerts tab.
    public var alertsSpeech: Speech {
        if alertsMessage != nil {
            return Speech(headline: "I cannot reach you", body: "For now, problems show only in the menu bar.")
        }
        return muted.isEmpty
            ? Speech(
                headline: "Only what matters",
                body: "I speak up for serious problems that last. Each kind has its own switch.")
            : Speech(
                headline: "Only what matters",
                body: "A muted problem stays quiet until tomorrow. It still shows in the menu bar and the app.")
    }
}
