import MacStethoSettings

extension ScanModel {
    /// The settings as last loaded, for the app to build the background collector from.
    public var loadedSettings: AppSettings { settings }

    /// Whether the doctor's face follows the health of the Mac, for the alert's picture.
    public var moodFollowsMac: Bool { choices.current.moodFollowsMac }

    /// Returns when the saved choices have no work left.
    public func waitForChoices() async {
        await choices.wait()
    }

    /// Returns when the history has no work left.
    public func waitForHistory() async {
        await history.wait()
    }

    /// Returns when the ignore list has no work left.
    public func waitForList() async {
        await ignored.wait()
    }
}
