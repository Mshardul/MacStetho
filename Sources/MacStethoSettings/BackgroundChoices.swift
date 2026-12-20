import Foundation

/// The choices about checking in the background, with what was asked and what is muted.
public struct BackgroundChoices: Codable, Equatable, Sendable {
    /// Whether the collector runs while the window is closed.
    public var monitoring: Bool
    /// Whether the first-run dialog has been answered or skipped.
    public var onboarded: Bool
    /// Whether the question about starting at login was asked when the window first closed.
    public var askedLoginAtClose: Bool
    /// Whether the question about alerts was asked at the first serious problem.
    public var askedAlertsAtProblem: Bool
    /// Whether the "I stay in the menu bar" dialog was shown.
    public var closeNoticeShown: Bool
    /// Whether to alert when the disk is almost full.
    public var alertDiskFull: Bool
    /// Whether to alert when an app is stuck.
    public var alertStuckApp: Bool
    /// Whether to alert when a startup item is first seen switched on.
    public var alertNewStartup: Bool
    /// Problems muted until a time, by problem id.
    public var mutedUntil: [String: Date]
    /// Whether the menu bar icon is grey instead of coloured. The mood dot keeps its colour.
    public var greyIcon: Bool

    /// The choices of a user who answered nothing yet.
    public init(
        monitoring: Bool = false, onboarded: Bool = false, askedLoginAtClose: Bool = false,
        askedAlertsAtProblem: Bool = false, closeNoticeShown: Bool = false, alertDiskFull: Bool = true,
        alertStuckApp: Bool = true, alertNewStartup: Bool = true, mutedUntil: [String: Date] = [:],
        greyIcon: Bool = false
    ) {
        self.greyIcon = greyIcon
        self.monitoring = monitoring
        self.onboarded = onboarded
        self.askedLoginAtClose = askedLoginAtClose
        self.askedAlertsAtProblem = askedAlertsAtProblem
        self.closeNoticeShown = closeNoticeShown
        self.alertDiskFull = alertDiskFull
        self.alertStuckApp = alertStuckApp
        self.alertNewStartup = alertNewStartup
        self.mutedUntil = mutedUntil
    }

    /// Reads a file saved before a choice existed: the choice takes its usual value.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let usual = BackgroundChoices()
        monitoring = try values.decodeIfPresent(Bool.self, forKey: .monitoring) ?? usual.monitoring
        onboarded = try values.decodeIfPresent(Bool.self, forKey: .onboarded) ?? usual.onboarded
        askedLoginAtClose = try values.decodeIfPresent(Bool.self, forKey: .askedLoginAtClose) ?? false
        askedAlertsAtProblem = try values.decodeIfPresent(Bool.self, forKey: .askedAlertsAtProblem) ?? false
        closeNoticeShown = try values.decodeIfPresent(Bool.self, forKey: .closeNoticeShown) ?? false
        alertDiskFull = try values.decodeIfPresent(Bool.self, forKey: .alertDiskFull) ?? true
        alertStuckApp = try values.decodeIfPresent(Bool.self, forKey: .alertStuckApp) ?? true
        alertNewStartup = try values.decodeIfPresent(Bool.self, forKey: .alertNewStartup) ?? true
        mutedUntil = try values.decodeIfPresent([String: Date].self, forKey: .mutedUntil) ?? [:]
        greyIcon = try values.decodeIfPresent(Bool.self, forKey: .greyIcon) ?? false
    }
}
