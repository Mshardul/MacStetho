import Foundation
import MacStethoCore
import MacStethoSettings
import Observation

/// Holds the live battery lists while the Battery page is open.
@MainActor @Observable
final class BatteryKeeper {
    private(set) var energy: [BatteryPageContent.EnergyRow] = []
    private(set) var unreadEnergy = 0
    private(set) var energyFailed = false
    private(set) var sleep: [SleepHolder] = []
    private(set) var sleepFailed = false
    private(set) var devices: [BluetoothDevice] = []
    private(set) var devicesFailed = false
    private(set) var picked: String?
    private(set) var showingCharge = false
    private(set) var ready = false

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var readNumber = 0
    private let energyReader: any EnergyRankingReading
    private let sleepReader: any SleepHoldingReading
    private let bluetooth: any BluetoothBatteryReading

    init(
        energy: any EnergyRankingReading, sleep: any SleepHoldingReading, bluetooth: any BluetoothBatteryReading
    ) {
        energyReader = energy
        sleepReader = sleep
        self.bluetooth = bluetooth
    }

    func read(limits: BatteryLimits) {
        task?.cancel()
        readNumber += 1
        let number = readNumber
        task = Task { await load(limits: limits, number: number) }
    }

    func pick(_ id: String?) { picked = id }

    func showCharge(_ charge: Bool) { showingCharge = charge }

    func release() {
        task?.cancel()
        readNumber += 1
        energy = []
        unreadEnergy = 0
        energyFailed = false
        sleep = []
        sleepFailed = false
        devices = []
        devicesFailed = false
        picked = nil
        showingCharge = false
        ready = false
    }

    func wait() async { await task?.value }

    private func load(limits: BatteryLimits, number: Int) async {
        async let energyRead = readEnergy(limits: limits)
        async let sleepRead = readSleep()
        async let deviceRead = readDevices()
        let ranked = await energyRead
        let holders = await sleepRead
        let found = await deviceRead
        guard number == readNumber else { return }
        energy = ranked.rows
        unreadEnergy = ranked.unread
        energyFailed = ranked.failed
        sleep = holders.items
        sleepFailed = holders.failed
        devices = found.items
        devicesFailed = found.failed
        ready = true
    }

    private func readEnergy(limits: BatteryLimits) async -> EnergyRank {

        do {
            var samples: [EnergySample] = []
            for index in 0..<limits.energySamples {
                if index > 0 {
                    try await Task.sleep(for: .milliseconds(limits.energySpacingMilliseconds))
                }
                samples.append(try await energyReader.sample())
            }
            return BatteryEnergy.rank(samples)
        } catch {
            return EnergyRank(rows: [], unread: 0, failed: true)
        }
    }

    private func readSleep() async -> LiveList<SleepHolder> {
        do { return LiveList(items: try await sleepReader.holders(), failed: false) } catch {
            return LiveList(items: [], failed: true)
        }
    }

    private func readDevices() async -> LiveList<BluetoothDevice> {
        do { return LiveList(items: try await bluetooth.devices(), failed: false) } catch {
            return LiveList(items: [], failed: true)
        }
    }
}

struct EnergyRank: Sendable {
    var rows: [BatteryPageContent.EnergyRow]
    var unread: Int
    var failed: Bool
}

private struct LiveList<Item: Sendable>: Sendable {
    var items: [Item]
    var failed: Bool
}

/// Ranks apps by the rise in processor energy between the first and last sample.
enum BatteryEnergy {
    static func rank(_ samples: [EnergySample]) -> EnergyRank {
        guard let first = samples.first, let last = samples.last, samples.count >= 2 else {
            return EnergyRank(rows: [], unread: 0, failed: true)
        }
        var unread = 0
        var totals: [String: UInt64] = [:]
        var before: [String: EnergyProcess] = [:]
        for process in first.processes { before[key(process)] = process }
        for process in last.processes {
            guard let start = before[key(process)]?.energyNanojoules, let end = process.energyNanojoules, end >= start
            else {
                unread += 1
                continue
            }
            totals[shown(process), default: 0] += end - start
        }
        let top = totals.values.max() ?? 0
        let rows = totals.sorted { $0.value > $1.value }.map { name, value in
            row(name: name, value: value, top: top)
        }
        return EnergyRank(rows: rows, unread: unread, failed: false)
    }

    private static func key(_ process: EnergyProcess) -> String { "\(process.id)-\(process.name)" }

    private static func shown(_ process: EnergyProcess) -> String { process.ownerName ?? process.name }

    private static func row(name: String, value: UInt64, top: UInt64) -> BatteryPageContent.EnergyRow {
        let share = top == 0 ? 0 : Double(value) / Double(top)
        let rank: String
        if value == top { rank = "High" } else if share >= 0.5 { rank = "Medium" } else { rank = "Low" }
        return BatteryPageContent.EnergyRow(
            id: name, name: name, note: "using energy now", rank: rank, percent: share * 100,
            tone: rank == "High" ? .warning : .normal)
    }
}
