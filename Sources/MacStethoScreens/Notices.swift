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
        case .invalidProcessorLimits:
            "A processor limit in your settings file does not make sense. I used a working one instead."
        case .invalidProcessesLimits:
            "A limit for the process list in your settings file does not make sense. I used a working one instead."
        case .invalidMemoryLimits:
            "A memory limit in your settings file does not make sense. I used a working one instead."
        case .invalidBatteryLimits:
            "A battery limit in your settings file does not make sense. I used a working one instead."
        case .invalidNetworkLimits:
            "A network limit in your settings file does not make sense. I used a working one instead."
        case .invalidHistoryLimits:
            "A history limit in your settings file does not make sense. I used a working one instead."
        case .invalidBackgroundLimits:
            "The background limits in your settings file do not make sense. I used working ones instead."
        case .invalidValue(let key):
            "“\(key)” in your settings file is not valid, so I ignored it."
        }
    }
}
