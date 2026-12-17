import MacStethoCore
import MacStethoScreens
import Testing

private func finding(_ level: Level) -> [Finding] {
    [Finding(id: "diskSpace.startupDisk", area: .disk, level: level, title: "x", explanation: "x")]
}

private func results(
    free: Double = 98e9, level: Level? = nil, reason: CouldNotCheckReason? = nil
) -> CheckupResults {
    let findings = level.map(finding) ?? []
    let outcome: CheckOutcome = reason.map { .couldNotCheck($0) } ?? .checked(findings)
    let readings = [
        Metric(name: "freeBytes", value: free, unit: .bytes),
        Metric(name: "totalBytes", value: 256e9, unit: .bytes),
    ]
    return CheckupResults(results: [
        CheckResult(checkID: "diskSpace", area: .disk, outcome: outcome, readings: reason == nil ? readings : [])
    ])
}

struct Row: Sendable {
    var input: CheckupResults
    var state: PartState
    var value: String
    var title: String
    var headline: String
    var body: String
    var mood: Mood
}

private let alone = "It is the only thing I can check so far."
private let unchecked = "I could not check your disk"

private let rows = [
    Row(
        input: results(), state: .healthy, value: "98 GB free of 256", title: "Your disk is in good health",
        headline: "Your disk looks fine.", body: alone, mood: .content),
    Row(
        input: results(free: 25e9, level: .needsAttention), state: .strained, value: "25 GB free of 256",
        title: "Your disk needs care", headline: "Your disk is running low.",
        body: "Updates and large files need room. \(alone)", mood: .worried),
    Row(
        input: results(free: 9e9, level: .serious), state: .critical, value: "9 GB free of 256",
        title: "Your disk needs care", headline: "Your disk is almost full.",
        body: "macOS may be unable to update, and apps may fail to save. \(alone)", mood: .worried),
    Row(
        input: results(reason: .permissionDenied), state: .couldNotCheck, value: "No disk access",
        title: unchecked, headline: "\(unchecked).", body: "Allow access, then check again.", mood: .puzzled),
    Row(
        input: results(reason: .failed), state: .couldNotCheck, value: "Not read",
        title: unchecked, headline: "\(unchecked).", body: "Try again. Nothing was changed.", mood: .puzzled),
]

@Test(arguments: rows)
func diskOutcomeDecidesHome(row: Row) {
    let home = HomeContent(results: row.input)
    #expect(home.parts.map(\.area) == [.processor, .memory, .disk, .battery])
    #expect(home.parts[2].state == row.state)
    #expect(home.parts[2].value == row.value)
    #expect(home.title == row.title)
    #expect(home.speech == Speech(headline: row.headline, body: row.body))
    #expect(home.mood == row.mood)
    #expect([0, 1, 3].allSatisfy { home.parts[$0].state == .notBuilt })
}

private let ignored: [(Level, String)] = [
    (.needsAttention, "Your disk is running low."), (.serious, "Your disk is almost full."),
]

@Test(arguments: ignored)
func anIgnoredWarningIsNotCalledHealthy(level: Level, headline: String) {
    let free = level == .serious ? 9e9 : 25e9
    let home = HomeContent(results: results(free: free, level: level), hidden: ["diskSpace.startupDisk"])
    #expect(home.parts[2].state == .ignored)
    #expect(home.parts[2].value == Format.diskSpace(freeBytes: free, totalBytes: 256e9))
    #expect(home.title == "Disk warning ignored")
    #expect(home.speech == Speech(headline: headline, body: "You asked me to leave it alone."))
    #expect(home.mood == .content)
}

@Test func onlyARefusedPermissionOffersAccess() {
    #expect(HomeContent(results: results(reason: .permissionDenied)).parts[2].offersAccess)
    #expect(!HomeContent(results: results(reason: .failed)).parts[2].offersAccess)
}

@Test func switchedOffSaysNothingWasChecked() {
    let home = HomeContent(results: CheckupResults(results: []), disabled: ["diskSpace"])
    #expect(home.parts[2].state == .switchedOff)
    #expect(home.title == "Nothing was checked")
    #expect(home.speech.body == "The disk check is switched off in your settings file.")
    #expect(home.mood == .content)
}

private func resourceResult(
    _ id: String, _ area: Area, level: Level? = nil, readings: [Metric] = []
) -> CheckResult {
    let found = level.map { [Finding(id: "\(id).x", area: area, level: $0, title: "x", explanation: "x")] } ?? []
    return CheckResult(checkID: id, area: area, outcome: .checked(found), readings: readings)
}

@Test func homeShowsProcessorAndMemory() {
    let memory = [
        Metric(name: "usedBytes", value: 6.3 * 1_073_741_824, unit: .bytes),
        Metric(name: "totalBytes", value: 8 * 1_073_741_824, unit: .bytes),
    ]
    let all =
        [
            resourceResult(
                "processor", .processor, level: .serious,
                readings: [Metric(name: "wholeMacPercent", value: 23, unit: .percent)]),
            resourceResult("memory", .memory, readings: memory),
        ] + results().results
    let home = HomeContent(results: CheckupResults(results: all))
    #expect(home.parts.map(\.state) == [.critical, .healthy, .healthy, .notBuilt])
    #expect(home.parts[0].value == "23% in use")
    #expect(home.parts[1].value == "6.3 of 8 GB used")
    #expect(home.title == "Your processor needs care")
    #expect(home.speech.headline == "A left-over helper is stuck on your processor.")
    #expect(home.mood == .worried)

    let healthy = [resourceResult("processor", .processor), resourceResult("memory", .memory)] + results().results
    let fine = HomeContent(results: CheckupResults(results: healthy))
    #expect(fine.title == "Your Mac is in good health")
    #expect(fine.speech.body == "I checked your processor, memory and disk.")

    let ignored = HomeContent(results: CheckupResults(results: all), hidden: ["processor.x"])
    #expect(ignored.parts[0].state == .ignored)
    #expect(ignored.title == "Processor warning ignored")
}

@Test func aSwitchedOffCheckIsNotCalledMissing() {
    let home = HomeContent(results: CheckupResults(results: []), disabled: ["diskSpace", "processor"])
    #expect(home.parts.map(\.state) == [.switchedOff, .notBuilt, .switchedOff, .notBuilt])
    #expect(home.title == "Nothing was checked")
    #expect(home.speech.body == "The checks are switched off in your settings file.")
}

private let moods: [([PartState], Mood)] = [
    ([.healthy, .notBuilt], .content), ([.couldNotCheck, .healthy], .puzzled),
    ([.strained, .couldNotCheck], .worried), ([.strained, .critical], .worried),
    ([.strained, .critical, .strained], .pleading),
]

@Test(arguments: moods)
func moodFollowsTheAreas(states: [PartState], mood: Mood) {
    #expect(Mood.following(states) == mood)
}

private let sizes: [(Double, String)] = [
    (98.9e9, "98 GB free of 256"), (1e9, "1 GB free of 256"),
    (999_999_999, "Less than 1 GB free of 256"), (0, "Less than 1 GB free of 256"),
]

@Test(arguments: sizes)
func freeSpaceIsNeverOverstated(free: Double, text: String) {
    #expect(Format.diskSpace(freeBytes: free, totalBytes: 256e9) == text)
}

private let ages: [(Double, String)] = [
    (-500, "Checked just now."), (59, "Checked just now."), (60, "Checked 1 minute ago."),
    (150, "Checked 2 minutes ago."), (3600, "Checked 1 hour ago."), (172_800, "Checked 2 days ago."),
]

@Test(arguments: ages)
func timeSinceTheCheck(seconds: Double, text: String) {
    #expect(Format.checkedAgo(seconds: seconds) == text)
}

@Test func machineLine() {
    #expect(Format.machine(Machine(chip: "Apple M1", memoryBytes: 8_589_934_592)) == "M1, 8 GB.")
}
