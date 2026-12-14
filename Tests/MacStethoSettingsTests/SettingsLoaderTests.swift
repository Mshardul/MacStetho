import Foundation
import MacStethoSettings
import Testing

/// Gives `body` a made-up settings file, or a path with no file, and removes it afterwards.
private func withFile(_ text: String?, body: (URL) throws -> Void) throws {
    let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: file) }
    try text?.write(to: file, atomically: true, encoding: .utf8)
    try body(file)
}

@Test func missingFileMeansDefaultsWithoutAProblem() throws {
    try withFile(nil) { file in
        #expect(SettingsLoader(file: file).load() == LoadedSettings(settings: .default, problems: []))
    }
    #expect(AppSettings.default.diskSpace.gigabytes == Thresholds(needsAttention: 30, serious: 10))
}

@Test(arguments: [
    ("not json", SettingsProblem.unreadableFile),
    (#"{"disabledChecks": []}"#, .unreadableFile),
    (#"{"version": 2}"#, .unsupportedVersion(2)),
])
func badFileMeansDefaultsAndIsLeftAlone(text: String, problem: SettingsProblem) throws {
    try withFile(text) { file in
        let loaded = SettingsLoader(file: file).load()
        let after = try String(contentsOf: file, encoding: .utf8)
        #expect(loaded == LoadedSettings(settings: .default, problems: [problem]))
        #expect(after == text)
    }
}

@Test func aFileFarTooBigForSettingsIsNotRead() throws {
    try withFile(#"{"version": 1}"# + String(repeating: " ", count: 1_000_000)) { file in
        let problems = SettingsLoader(file: file).load().problems
        #expect(problems == [.unreadableFile])
    }
}

@Test func userValuesApplyAndUnknownKeysAreIgnored() throws {
    let text = #"""
        {"version": 1, "extra": true, "disabledChecks": ["diskSpace"], "folders": {"made": ["up"]},
         "diskSpace": {"percent": {"needsAttention": 15, "serious": 5}}}
        """#
    try withFile(text) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.problems.isEmpty)
        #expect(loaded.settings.diskSpace == DiskSpaceLimits(percent: Thresholds(needsAttention: 15, serious: 5)))
        #expect(loaded.settings.disabledChecks == ["diskSpace"])
        #expect(loaded.settings.folders == ["made": ["up"]])
    }
}

@Test(arguments: [
    #"{}"#,
    #"{"gigabytes": {"needsAttention": 10, "serious": 30}}"#,
    #"{"gigabytes": {"needsAttention": 10, "serious": 10}}"#,
    #"{"gigabytes": {"needsAttention": 30, "serious": -1}}"#,
    #"{"percent": {"needsAttention": 101, "serious": 5}}"#,
    #"{"gigabytes": {"needsAttention": 30}}"#,
    #"{"gigabytes": {"needsAttention": 30, "serious": "5"}}"#,
    #""thirty""#,
])
func invalidLimitsKeepTheLastWorkingOnes(limits: String) throws {
    let lastWorking = DiskSpaceLimits(gigabytes: Thresholds(needsAttention: 50, serious: 20))
    let text = #"{"version": 1, "disabledChecks": ["a"], "diskSpace": \#(limits)}"#
    try withFile(text) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: lastWorking)
        #expect(loaded.settings.diskSpace == lastWorking)
        #expect(loaded.settings.disabledChecks == ["a"])
        #expect(loaded.problems == [.invalidDiskLimits])
        let after = try String(contentsOf: file, encoding: .utf8)
        #expect(after == text)
    }
}

@Test(arguments: [
    (#""disabledChecks": "diskSpace""#, "disabledChecks"),
    (#""folders": []"#, "folders"),
])
func oneBadValueDoesNotSpoilTheOthers(entry: String, key: String) throws {
    let limits = #""diskSpace": {"percent": {"needsAttention": 15, "serious": 5}}"#
    try withFile(#"{"version": 1, \#(limits), \#(entry)}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.diskSpace == DiskSpaceLimits(percent: Thresholds(needsAttention: 15, serious: 5)))
        #expect(loaded.problems == [.invalidValue(key)])
    }
}

@Test func senselessLastWorkingLimitsFallBackToTheDefaults() throws {
    try withFile(#"{"version": 1, "diskSpace": {}}"#) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: DiskSpaceLimits())
        #expect(loaded.settings.diskSpace == .default)
    }
}
