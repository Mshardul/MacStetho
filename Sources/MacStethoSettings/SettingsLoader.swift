import Foundation

/// The settings in use: the defaults with the user's changes.
public struct AppSettings: Equatable, Sendable {
    /// Limits of the disk space check.
    public var diskSpace: DiskSpaceLimits
    /// Limits of the processor check.
    public var processor: ProcessorLimits
    /// Limits of the process list.
    public var processes: ProcessesLimits
    /// Limits of the memory check.
    public var memory: MemoryLimits
    /// Limits of the battery check and page.
    public var battery: BatteryLimits
    /// Limits of the network check and page.
    public var network: NetworkLimits
    /// Limits of the saved history.
    public var history: HistoryLimits
    /// Limits of the background collector.
    public var background: BackgroundLimits
    /// Checks that do not run, by id.
    public var disabledChecks: Set<String>
    /// Folders each check searches, by check id.
    public var folders: [String: [String]]

    /// Settings from their parts.
    public init(
        diskSpace: DiskSpaceLimits = .default,
        processor: ProcessorLimits = .default,
        processes: ProcessesLimits = .default,
        memory: MemoryLimits = .default,
        battery: BatteryLimits = .default,
        network: NetworkLimits = .default,
        history: HistoryLimits = .default,
        background: BackgroundLimits = .default,
        disabledChecks: Set<String> = [],
        folders: [String: [String]] = [:]
    ) {
        self.diskSpace = diskSpace
        self.processor = processor
        self.processes = processes
        self.memory = memory
        self.battery = battery
        self.network = network
        self.history = history
        self.background = background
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
    /// The processor limits in the file make no sense.
    case invalidProcessorLimits
    /// The process list limits in the file make no sense.
    case invalidProcessesLimits
    /// The memory limits in the file make no sense.
    case invalidMemoryLimits
    /// The battery limits in the file make no sense.
    case invalidBatteryLimits
    /// The network limits in the file make no sense.
    case invalidNetworkLimits
    /// The history limits in the file make no sense.
    case invalidHistoryLimits
    /// The background limits in the file make no sense.
    case invalidBackgroundLimits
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

    /// Loads the settings. `lastWorking` replaces limits that make no sense.
    public func load(lastWorking: LastWorking = .default) -> LoadedSettings {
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

    private func apply(_ changes: Changes, lastWorking: LastWorking) -> LoadedSettings {
        var settings = AppSettings()
        var problems: [SettingsProblem] = []
        if let limits = checked(changes.diskSpace, lastWorking.diskSpace, .invalidDiskLimits, &problems) {
            settings.diskSpace = limits
        }
        if let limits = resolved(changes.processor, lastWorking.processor, .invalidProcessorLimits, &problems) {
            settings.processor = limits
        }
        if let limits = resolved(changes.processes, lastWorking.processes, .invalidProcessesLimits, &problems) {
            settings.processes = limits
        }
        if let limits = resolved(changes.memory, lastWorking.memory, .invalidMemoryLimits, &problems) {
            settings.memory = limits
        }
        if let limits = resolved(changes.battery, lastWorking.battery, .invalidBatteryLimits, &problems) {
            settings.battery = limits
        }
        if let limits = resolved(changes.network, lastWorking.network, .invalidNetworkLimits, &problems) {
            settings.network = limits
        }
        if let limits = resolved(changes.history, lastWorking.history, .invalidHistoryLimits, &problems) {
            settings.history = limits
        }
        if let limits = resolved(changes.background, lastWorking.background, .invalidBackgroundLimits, &problems) {
            settings.background = limits
        }
        applyLists(changes, to: &settings, &problems)
        return LoadedSettings(settings: settings, problems: problems)
    }

    private func applyLists(_ changes: Changes, to settings: inout AppSettings, _ problems: inout [SettingsProblem]) {
        if let entry = changes.disabledChecks {
            settings.disabledChecks = entry.value ?? []
            if entry.value == nil { problems.append(.invalidValue("disabledChecks")) }
        }
        if let entry = changes.folders {
            settings.folders = entry.value ?? [:]
            if entry.value == nil { problems.append(.invalidValue("folders")) }
        }
    }

    /// The limits in the file if they make sense, otherwise the last working ones, or the defaults if those
    /// make no sense either, and the problem is noted. Nothing when the file has no such entry.
    private func checked<Limits: CheckedLimits>(
        _ entry: Entry<Limits>?, _ lastWorking: Limits, _ problem: SettingsProblem, _ problems: inout [SettingsProblem]
    ) -> Limits? {
        guard let entry else { return nil }
        if let limits = entry.value, limits.isValid { return limits }
        problems.append(problem)
        return lastWorking.isValid ? lastWorking : Limits.standard
    }

    /// A block of limits where each field stands alone: a wrong or missing field takes its default. A block that is
    /// not an object, or still makes no sense, takes the last working limits. Nothing when the file has no such block.
    private func resolved<Fields: LimitFields>(
        _ entry: Entry<Fields>?, _ lastWorking: Fields.Limits, _ problem: SettingsProblem,
        _ problems: inout [SettingsProblem]
    ) -> Fields.Limits? {
        guard let entry else { return nil }
        guard let fields = entry.value else {
            problems.append(problem)
            return lastWorking.isValid ? lastWorking : .standard
        }
        let result = fields.resolve(lastWorking: lastWorking)
        if result.hadWrongField { problems.append(problem) }
        return result.limits
    }

    private struct Header: Decodable {
        let version: Int
    }

    private struct Changes: Decodable {
        let diskSpace: Entry<DiskSpaceLimits>?
        let processor: Entry<ProcessorFields>?
        let processes: Entry<ProcessesFields>?
        let memory: Entry<MemoryFields>?
        let battery: Entry<BatteryFields>?
        let network: Entry<NetworkFields>?
        let history: Entry<HistoryFields>?
        let background: Entry<BackgroundFields>?
        let disabledChecks: Entry<Set<String>>?
        let folders: Entry<[String: [String]]>?
    }
}
