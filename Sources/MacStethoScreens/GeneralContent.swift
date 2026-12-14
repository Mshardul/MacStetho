/// What Settings > General shows.
public struct GeneralContent: Equatable, Sendable {
    /// Whether the doctor's face follows the health of the Mac.
    public let moodFollowsMac: Bool
    /// What went wrong with the saved choices.
    public let message: String?

    /// The tab from its parts.
    public init(moodFollowsMac: Bool = true, message: String? = nil) {
        self.moodFollowsMac = moodFollowsMac
        self.message = message
    }

    /// What the doctor says.
    public var speech: Speech {
        moodFollowsMac
            ? Speech(headline: "Make me yours", body: "Change how I look and when I speak up.")
            : Speech(headline: "A straight face", body: "I will keep this expression.")
    }
}
