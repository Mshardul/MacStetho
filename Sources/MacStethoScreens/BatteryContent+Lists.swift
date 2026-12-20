import MacStethoCore
import MacStethoSettings

@MainActor
extension BatteryContent {
    static func sleepFacts(_ keeper: BatteryKeeper) -> [ResourcePageContent.Fact] {
        keeper.sleep.map { holder in
            let value =
                holder.holdsSystemSleep && holder.holdsDisplaySleep
                ? "Mac and screen" : holder.holdsDisplaySleep ? "screen" : "Mac"
            return ResourcePageContent.Fact(label: holder.shownName, value: value)
        }
    }

    static func sleepEmpty(_ keeper: BatteryKeeper) -> String? {
        if keeper.sleepFailed { return "I could not read what is keeping your Mac awake." }
        if keeper.ready, keeper.sleep.isEmpty { return "Nothing is keeping your Mac awake." }
        return nil
    }

    static func deviceFacts(_ keeper: BatteryKeeper, limits: BatteryLimits) -> [ResourcePageContent.Fact] {
        keeper.devices.map { device in
            guard let percent = device.percent else {
                return ResourcePageContent.Fact(label: device.name, value: "not shown")
            }
            let soon = percent <= limits.bluetoothChargeSoonPercent
            return ResourcePageContent.Fact(
                label: device.name, value: soon ? "\(percent)%, charge soon" : "\(percent)%")
        }
    }

    static func devicesEmpty(_ keeper: BatteryKeeper) -> String? {
        if keeper.devicesFailed { return "I could not read Bluetooth devices." }
        if keeper.ready, keeper.devices.isEmpty {
            return "I found no Bluetooth device that reports a battery."
        }
        return nil
    }

    static func detail(_ keeper: BatteryKeeper) -> ResourcePageContent.Detail? {
        guard let id = keeper.picked, let row = keeper.energy.first(where: { $0.id == id }) else { return nil }
        let holding = keeper.sleep.contains { $0.shownName == id }
        return ResourcePageContent.Detail(
            title: row.name, tag: nil, why: "Using energy now.",
            note: holding ? "It is keeping your Mac awake." : "It is using energy now.",
            facts: [
                ResourcePageContent.Fact(label: "Belongs to", value: row.name),
                ResourcePageContent.Fact(label: "Energy", value: row.rank),
                ResourcePageContent.Fact(label: "Sleep", value: holding ? "holding" : "not holding"),
            ],
            isSystem: false, links: [.showInProcesses(name: row.name, startedAt: nil)])
    }
}
