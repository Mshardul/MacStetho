import Foundation
import MacStethoCore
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

struct FakeDisk: Check {
    var gate: Gate?
    let id = "diskSpace"
    let area = Area.disk

    func collect() async throws -> Int {
        await gate?.pass()
        return 0
    }

    func judge(_ facts: Int) -> [Finding] { [] }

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
    machine: FakeMachine = FakeMachine(), hold: Duration = .zero
) -> ScanModel {
    ScanModel(
        settings: { _ in loaded },
        checks: { _ in [FakeDisk(gate: gate)] },
        machine: machine, minimumCheckingTime: hold, now: { Date(timeIntervalSince1970: 0) })
}
