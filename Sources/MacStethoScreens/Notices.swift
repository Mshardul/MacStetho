import MacStethoSettings

extension SettingsProblem {
    /// The problem in words for the user. It never holds file contents or a path.
    var notice: String {
        switch self {
        case .unreadableFile:
            "Your settings file could not be read. The usual limits are in use."
        case .unsupportedVersion:
            "Your settings file is in a format I do not know. The usual limits are in use."
        case .invalidDiskLimits:
            "The disk limits in your settings file do not make sense. The last working ones are in use."
        case .invalidValue(let key):
            "“\(key)” in your settings file is not valid, so I ignored it."
        }
    }
}
