import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoScreens
import MacStethoSettings

/// Holds a check until opened, and ignores cancellation.
actor Gate {
    private var isOpen = false
    private var isEntered = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var watching: [CheckedContinuation<Void, Never>] = []
    private(set) var passes = 0

    func pass() async {
        passes += 1
        isEntered = true
        for continuation in watching { continuation.resume() }
        watching = []
        if !isOpen { await withCheckedContinuation { waiting.append($0) } }
    }

    func entered() async {
        if !isEntered { await withCheckedContinuation { watching.append($0) } }
    }

    func open() {
        isOpen = true
        for continuation in waiting { continuation.resume() }
        waiting = []
    }

    func close() {
        isOpen = false
        isEntered = false
    }
}

struct StoreError: Error {}

actor FakeStore: IgnoreStoring {
    private(set) var entries: [IgnoredFinding]
    private(set) var saves = 0
    var failsLoad = false
    var failsSave = false
    private let gate: Gate?

    init(_ entries: [IgnoredFinding] = [], gate: Gate? = nil) {
        self.entries = entries
        self.gate = gate
    }

    func fail(load: Bool = false, save: Bool = false) {
        failsLoad = load
        failsSave = save
    }

    func load() async throws -> [IgnoredFinding] {
        await gate?.pass()
        if failsLoad { throw StoreError() }
        return entries
    }

    func save(_ entries: [IgnoredFinding]) async throws {
        if failsSave { throw StoreError() }
        saves += 1
        self.entries = entries
    }

    func startNew() async throws {
        failsLoad = false
        entries = []
    }
}

actor FakePreferences: PreferenceStoring {
    private(set) var saved: Preferences
    private var failsLoad = false
    private var failsSave = false
    private let gate: Gate?

    init(_ saved: Preferences = Preferences(), gate: Gate? = nil) {
        self.saved = saved
        self.gate = gate
    }

    func fail(load: Bool = false, save: Bool = false) {
        failsLoad = load
        failsSave = save
    }

    func load() async throws -> Preferences {
        await gate?.pass()
        if failsLoad { throw StoreError() }
        return saved
    }

    func save(_ preferences: Preferences) async throws {
        if failsSave { throw StoreError() }
        saved = preferences
    }
}

struct FakeDisk: Check {
    var gate: Gate?
    var level: Level?
    var fails = false
    let id = "diskSpace"
    let area = Area.disk
    let name: StaticString = "disk space"

    func collect() async throws -> Int {
        await gate?.pass()
        if fails { throw ReadError.unavailable }
        return 0
    }

    func judge(_ facts: Int) -> [Finding] {
        guard let level else { return [] }
        let finding = Finding(
            id: "diskSpace.startupDisk", area: area, level: level, title: "Startup disk running low",
            explanation: "Made up.", metrics: readings(facts))
        return [finding]
    }

    func readings(_ facts: Int) -> [Metric] {
        [Metric(name: "freeBytes", value: 98e9, unit: .bytes), Metric(name: "totalBytes", value: 256e9, unit: .bytes)]
    }
}

struct FakeMachine: MachineReading {
    var fails = false

    func machine() async throws -> Machine {
        if fails { throw ReadError.unavailable }
        return Machine(chip: "Apple M1", memoryBytes: 8_589_934_592)
    }
}

@MainActor
func makeModel(
    gate: Gate? = nil, loaded: LoadedSettings = LoadedSettings(settings: .default, problems: []),
    machine: FakeMachine = FakeMachine(), hold: Duration = .zero,
    disk: FakeDisk? = nil, store: FakeStore = FakeStore(), choices: FakePreferences = FakePreferences(),
    extra: [any Check] = [], history: any HistoryStoring = InMemoryHistoryStore()
) -> ScanModel {
    ScanModel(
        settings: { _ in loaded },
        checks: { _ in [disk ?? FakeDisk(gate: gate)] + extra },
        machine: machine, ignored: store, preferences: choices, history: history, minimumCheckingTime: hold,
        now: { Date(timeIntervalSince1970: 0) })
}
