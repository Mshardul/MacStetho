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
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(diskSpace: lastWorking))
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

@Test func badLimitsFallBackAndAreReported() throws {
    let processor = ProcessorLimits(highPercent: 80, samples: 6, spacingMilliseconds: 500, leftoverFloorPercent: 5)
    let memory = MemoryLimits(
        swapNeedsAttentionGigabytes: 3, swapSeriousGigabytes: 6, serverDays: 2, serverMemoryMegabytes: 300,
        runtimes: ["made-up"])
    let text = #"""
        {"version": 1,
         "diskSpace": {"percent": {"needsAttention": 15, "serious": 5}},
         "processor": "fast",
         "memory": {"swapNeedsAttentionGigabytes": 5, "swapSeriousGigabytes": 2, "serverDays": 1}}
        """#
    try withFile(text) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(processor: processor, memory: memory))
        #expect(loaded.settings.processor == processor)
        #expect(loaded.settings.memory == memory)
        #expect(loaded.settings.diskSpace == DiskSpaceLimits(percent: Thresholds(needsAttention: 15, serious: 5)))
        #expect(loaded.problems == [.invalidProcessorLimits, .invalidMemoryLimits])
    }
}

@Test func aPartialBlockKeepsItsFieldsAndDefaultsTheRest() throws {
    let text = #"{"version": 1, "processor": {"highPercent": 70}, "memory": {"serverDays": 3, "runtimes": ["deno"]}}"#
    try withFile(text) { file in
        let loaded = SettingsLoader(file: file).load()
        let processor = ProcessorLimits(
            highPercent: 70, samples: 5, spacingMilliseconds: 1000, leftoverFloorPercent: 10)
        let memory = MemoryLimits(
            swapNeedsAttentionGigabytes: 2, swapSeriousGigabytes: 4, serverDays: 3, serverMemoryMegabytes: 200,
            runtimes: ["deno"])
        #expect(loaded.settings.processor == processor)
        #expect(loaded.settings.memory == memory)
        #expect(loaded.problems.isEmpty)
    }
}

@Test func oneBadFieldFallsBackAloneAndIsReported() throws {
    let text = """
        {"version": 1,
         "processor": {"highPercent": 0, "samples": 7, "spacingMilliseconds": "slow"},
         "memory": {"swapNeedsAttentionGigabytes": 0, "swapSeriousGigabytes": 8, "serverMemoryMegabytes": 500}}
        """
    try withFile(text) { file in
        let loaded = SettingsLoader(file: file).load()
        let processor = ProcessorLimits(
            highPercent: 90, samples: 7, spacingMilliseconds: 1000, leftoverFloorPercent: 10)
        let memory = MemoryLimits(
            swapNeedsAttentionGigabytes: 2, swapSeriousGigabytes: 8, serverDays: 1, serverMemoryMegabytes: 500,
            runtimes: MemoryLimits.default.runtimes)
        #expect(loaded.settings.processor == processor)
        #expect(loaded.settings.memory == memory)
        #expect(loaded.problems == [.invalidProcessorLimits, .invalidMemoryLimits])
    }
}

@Test func badHistoryLimitsFallBackAndAreReported() throws {
    let working = HistoryLimits(
        keepDays: 30, sizeCapMegabytes: 20, processesPerPoint: 5, minimumPoints: 4, minimumTrendDays: 3,
        lookBackDays: 10)
    // One wrong field takes its default and is reported; the other fields stay.
    try withFile(#"{"version": 1, "history": {"keepDays": 0, "sizeCapMegabytes": 20}}"#) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(history: working))
        let expected = HistoryLimits(
            keepDays: 90, sizeCapMegabytes: 20, processesPerPoint: 8, minimumPoints: 3, minimumTrendDays: 2,
            lookBackDays: 7)
        #expect(loaded.settings.history == expected)
        #expect(loaded.problems == [.invalidHistoryLimits])
    }
    // A block that is not an object, or whose look-back is shorter than the trend days, takes the last working limits.
    try withFile(#"{"version": 1, "history": "long"}"#) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(history: working))
        #expect(loaded.settings.history == working)
        #expect(loaded.problems == [.invalidHistoryLimits])
    }
    try withFile(#"{"version": 1, "history": {"minimumTrendDays": 20, "lookBackDays": 5}}"#) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(history: working))
        #expect(loaded.settings.history.isValid)
        #expect(loaded.problems == [.invalidHistoryLimits])
    }
}

@Test func badBackgroundLimitsFallBackAndAreReported() throws {
    let working = BackgroundLimits(
        fastSeconds: 10, normalSeconds: 45, slowSeconds: 200, processReadMinutes: 3, historyMinutes: 10,
        diskLastsMinutes: 5, stuckLastsMinutes: 15, startupReadMinutes: 15)
    // Intervals that go the wrong way round take their defaults together; the other fields stay.
    let wrongWayRound = #"{"version": 1, "background": {"normalSeconds": 40, "fastSeconds": 50, "historyMinutes": 30}}"#
    try withFile(wrongWayRound) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(background: working))
        #expect(loaded.settings.background.fastSeconds == 15)
        #expect(loaded.settings.background.normalSeconds == 60)
        #expect(loaded.settings.background.historyMinutes == 30)
        #expect(loaded.problems == [.invalidBackgroundLimits])
    }
    // A block that is not an object takes the last working limits.
    try withFile(#"{"version": 1, "background": "often"}"#) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(background: working))
        #expect(loaded.settings.background == working)
        #expect(loaded.problems == [.invalidBackgroundLimits])
    }
    // No block means the defaults and no problem.
    try withFile(#"{"version": 1}"#) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(background: working))
        #expect(loaded.settings.background == .default)
        #expect(loaded.problems.isEmpty)
    }
}

@Test func startupReadMinutesFallBackAndAreReported() throws {
    try withFile(#"{"version": 1, "background": {"startupReadMinutes": 3}}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.background.startupReadMinutes == 15)
        #expect(loaded.problems == [.invalidBackgroundLimits])
    }
    try withFile(#"{"version": 1, "background": {"startupReadMinutes": 20}}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.background.startupReadMinutes == 20)
        #expect(loaded.problems.isEmpty)
    }
}

@Test func processesLimitsFallBackFieldByField() throws {
    try withFile(#"{"version": 1, "processes": {"maxRows": 10, "gapMilliseconds": 500}}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.processes.maxRows == 1_000)
        #expect(loaded.settings.processes.gapMilliseconds == 500)
        #expect(loaded.problems == [.invalidProcessesLimits])
    }
    try withFile(#"{"version": 1}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.processes == .default)
        #expect(loaded.problems.isEmpty)
    }
}

@Test func senselessLastWorkingLimitsFallBackToTheDefaults() throws {
    try withFile(#"{"version": 1, "diskSpace": {}}"#) { file in
        let loaded = SettingsLoader(file: file).load(lastWorking: LastWorking(diskSpace: DiskSpaceLimits()))
        #expect(loaded.settings.diskSpace == .default)
    }
}

@Test func networkLimitsFallBackFieldByField() throws {
    try withFile(#"{"version": 1, "network": {"leftoverFloorMegabytes": 50}}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.network.leftoverFloorMegabytes == 50)
        #expect(loaded.settings.network.rateSamples == 2)
        #expect(loaded.settings.network.rateSpacingMilliseconds == 1000)
        #expect(loaded.settings.network.nettopTimeoutSeconds == 8)
        #expect(loaded.problems.isEmpty)
    }
    try withFile(#"{"version": 1, "network": {"leftoverFloorMegabytes": 0, "rateSamples": 3}}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.network.leftoverFloorMegabytes == 50)
        #expect(loaded.settings.network.rateSamples == 3)
        #expect(loaded.problems == [.invalidNetworkLimits])
    }
    try withFile(#"{"version": 1}"#) { file in
        let loaded = SettingsLoader(file: file).load()
        #expect(loaded.settings.network == .default)
        #expect(loaded.problems.isEmpty)
    }
}
