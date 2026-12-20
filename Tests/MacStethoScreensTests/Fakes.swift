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

/// A made-up process list that can be held at a gate or made to fail.
struct FakeInventory: ProcessInventory {
    var snapshot = madeUpInventory()
    var gate: Gate?
    var fails: ReadError?

    func inventory(limit: Int, gap: Duration) async throws -> ProcessInventorySnapshot {
        await gate?.pass()
        if let fails { throw fails }
        return snapshot
    }
}

/// Made-up startup items that can be held at a gate, made to fail, or made to ignore a switch. Records each switch.
actor FakeStartup: StartupReading, StartupSwitching {
    private(set) var items: [StartupItem]
    private(set) var switched: [String] = []
    var unreadable = 0
    var failsRead: ReadError?
    var failsSwitch = false
    /// A switch that succeeds but changes nothing.
    var ignoresSwitch = false
    let gate: Gate?

    init(items: [StartupItem] = madeUpStartupItems(), gate: Gate? = nil) {
        self.items = items
        self.gate = gate
    }

    func fail(read: ReadError? = nil, switching: Bool = false, ignoring: Bool = false) {
        failsRead = read
        failsSwitch = switching
        ignoresSwitch = ignoring
    }

    func setUnreadable(_ count: Int) {
        unreadable = count
    }

    func items() async throws -> StartupSnapshot {
        await gate?.pass()
        if let failsRead { throw failsRead }
        return StartupSnapshot(items: items, unreadable: unreadable, takenAt: Date(timeIntervalSince1970: 0))
    }

    func setOn(_ isOn: Bool, itemID: String) async throws {
        switched.append("\(itemID)=\(isOn)")
        if failsSwitch { throw ReadError.unavailable }
        guard !ignoresSwitch else { return }
        items = items.map { item in
            item.id == itemID
                ? StartupItem(
                    id: item.id, name: item.name, owner: item.owner, source: item.source, isOn: isOn,
                    programExists: item.programExists, executableName: item.executableName) : item
        }
    }
}

/// A user agent that runs, one whose program is gone, an agent for every user and a system daemon, all made up.
func madeUpStartupItems() -> [StartupItem] {
    [
        StartupItem(
            id: "com.example.photoupdater", name: "photoupdater",
            owner: .app(name: "Photo tool", isRunning: false), source: .user, isOn: true, programExists: true,
            executableName: "photoupdater"),
        StartupItem(
            id: "com.example.printerhelper", name: "printerhelper", owner: .none, source: .user, isOn: true,
            programExists: false, executableName: "printerhelper"),
        StartupItem(
            id: "com.example.chat", name: "chatd", owner: .none, source: .allUsers, isOn: true, programExists: true,
            executableName: "chatd"),
        StartupItem(
            id: "com.example.diskdriver", name: "diskdriverd", owner: .unknown, source: .system, isOn: true,
            programExists: true, executableName: "diskdriverd"),
    ]
}

/// When the made-up `node` started.
let nodeStart = Date(timeIntervalSince1970: 1_000)

/// A dev server, a helper of a closed app and a part of macOS, all made up.
func madeUpInventory() -> ProcessInventorySnapshot {
    let node = InventoryProcess(
        id: 412, name: "node", owner: .none, isSystem: false, starter: .process(name: "zsh"), startedAt: nodeStart,
        processorPercent: 1, memoryBytes: 1_181_116_006, listeningPorts: [3000])
    let helper = InventoryProcess(
        id: 77, name: "Adobe Creative Cloud Helper", owner: .app(name: "Adobe Creative Cloud", isRunning: false),
        isSystem: false, starter: .launchd, startedAt: Date(timeIntervalSince1970: 2_000), processorPercent: 97,
        memoryBytes: 214_748_364, listeningPorts: [])
    let launchd = InventoryProcess(
        id: 1, name: "launchd", owner: .none, isSystem: true, starter: .unknown,
        startedAt: Date(timeIntervalSince1970: 10), processorPercent: 0, memoryBytes: 9_437_184, listeningPorts: [])
    return ProcessInventorySnapshot(
        processes: [node, helper, launchd], totalFound: 3, takenAt: Date(timeIntervalSince1970: 3_000))
}

@MainActor
func makeModel(
    gate: Gate? = nil, loaded: LoadedSettings = LoadedSettings(settings: .default, problems: []),
    machine: FakeMachine = FakeMachine(), hold: Duration = .zero,
    disk: FakeDisk? = nil, store: FakeStore = FakeStore(), choices: FakePreferences = FakePreferences(),
    extra: [any Check] = [], history: any HistoryStoring = InMemoryHistoryStore(),
    inventory: any ProcessInventory = FakeInventory(), startup: FakeStartup = FakeStartup()
) -> ScanModel {
    ScanModel(
        settings: { _ in loaded },
        checks: { _ in [disk ?? FakeDisk(gate: gate)] + extra },
        machine: machine, ignored: store, preferences: choices, history: history, inventory: inventory,
        startupReader: startup, startupSwitcher: startup, minimumCheckingTime: hold,
        now: { Date(timeIntervalSince1970: 0) })
}
