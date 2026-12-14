import Foundation

/// The settings in use: the defaults with the user's changes.
public struct AppSettings: Equatable, Sendable {
    /// Limits of the disk space check.
    public var diskSpace: DiskSpaceLimits
    /// Checks that do not run, by id.
    public var disabledChecks: Set<String>
    /// Folders each check searches, by check id.
    public var folders: [String: [String]]

    /// Settings from their parts.
    public init(
        diskSpace: DiskSpaceLimits = .default,
        disabledChecks: Set<String> = [],
        folders: [String: [String]] = [:]
    ) {
        self.diskSpace = diskSpace
        self.disabledChecks = disabledChecks
        self.folders = folders
    }

    /// The settings of a user who changed nothing.
    public static let `default` = AppSettings()
}

/// Something wrong with the settings file, to tell the user about.
public enum SettingsProblem: Equatable, Sendable {
    /// The file is there but cannot be read or understood.
    case unreadableFile
    /// The file is in a format this version does not know.
    case unsupportedVersion(Int)
    /// The disk limits in the file make no sense.
    case invalidDiskLimits
    /// Another setting in the file, named by its key, is of the wrong kind.
    case invalidValue(String)
}

/// The settings to use, and what was wrong with the file.
public struct LoadedSettings: Equatable, Sendable {
    /// The settings to use.
    public let settings: AppSettings
    /// What to tell the user.
    public let problems: [SettingsProblem]

    /// Settings with their problems.
    public init(settings: AppSettings, problems: [SettingsProblem]) {
        self.settings = settings
        self.problems = problems
    }
}

/// Reads the settings file. It never writes it.
public struct SettingsLoader: Sendable {
    private static let version = 1
    private static let largestFile = 1_000_000

    private let file: URL

    /// A loader for one file.
    public init(file: URL) {
        self.file = file
    }

    /// Where the app keeps the settings file.
    public static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "MacStetho/settings.json")
    }

    /// Loads the settings. `lastWorking` replaces disk limits that make no sense.
    public func load(lastWorking: DiskSpaceLimits = .default) -> LoadedSettings {
        do {
            let data = try contents()
            let found = try JSONDecoder().decode(Header.self, from: data).version
            guard found == Self.version else {
                return LoadedSettings(settings: .default, problems: [.unsupportedVersion(found)])
            }
            let changes = try JSONDecoder().decode(Changes.self, from: data)
            return apply(changes, lastWorking: lastWorking)
        } catch CocoaError.fileReadNoSuchFile {
            return LoadedSettings(settings: .default, problems: [])
        } catch {
            return LoadedSettings(settings: .default, problems: [.unreadableFile])
        }
    }

    /// Reads only an ordinary file of a sensible size, so a pipe or a huge file cannot hang the app.
    private func contents() throws -> Data {
        let target = file.resolvingSymlinksInPath()
        let values = try target.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize, size <= Self.largestFile else {
            throw CocoaError(.fileReadUnknown)
        }
        return try Data(contentsOf: target)
    }

    private func apply(_ changes: Changes, lastWorking: DiskSpaceLimits) -> LoadedSettings {
        var settings = AppSettings()
        var problems: [SettingsProblem] = []
        if let entry = changes.diskSpace {
            if let limits = entry.value, limits.isValid {
                settings.diskSpace = limits
            } else {
                settings.diskSpace = lastWorking.isValid ? lastWorking : .default
                problems.append(.invalidDiskLimits)
            }
        }
        if let entry = changes.disabledChecks {
            settings.disabledChecks = entry.value ?? []
            if entry.value == nil { problems.append(.invalidValue("disabledChecks")) }
        }
        if let entry = changes.folders {
            settings.folders = entry.value ?? [:]
            if entry.value == nil { problems.append(.invalidValue("folders")) }
        }
        return LoadedSettings(settings: settings, problems: problems)
    }

    private struct Header: Decodable {
        let version: Int
    }

    private struct Changes: Decodable {
        let diskSpace: Entry<DiskSpaceLimits>?
        let disabledChecks: Entry<Set<String>>?
        let folders: Entry<[String: [String]]>?
    }

    /// A setting that may be of the wrong kind without spoiling the rest of the file.
    private struct Entry<Value: Decodable>: Decodable {
        let value: Value?

        init(from decoder: any Decoder) {
            value = try? Value(from: decoder)
        }
    }
}
