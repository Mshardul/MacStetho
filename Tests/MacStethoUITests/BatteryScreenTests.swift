import Foundation
import MacStethoCore
import MacStethoScreens
import Testing

@testable import MacStethoUI

private func graph(_ title: String) -> TrendGraph {
    TrendGraph(
        title: title, yLabels: ["100%", "0%"], dots: [],
        emptyMessage: "I need at least 3 checkups to draw this. I have 1.")
}

private func page(
    title: String, tiles: [BatteryPageContent.Tile] = [], energy: [BatteryPageContent.EnergyRow] = [],
    sleepEmpty: String? = "Nothing is keeping your Mac awake.",
    devicesEmpty: String? = "I found no Bluetooth device that reports a battery.",
    healthFailed: String? = nil
) -> BatteryPageContent {
    BatteryPageContent(
        state: .ready, title: title, subtitle: "Made up.", tiles: tiles, capacityGraph: graph("Capacity"),
        chargeGraph: graph("Charge"), showGraphs: !tiles.isEmpty, showingCharge: false, energy: energy,
        energyNotice: nil, sleep: [], sleepEmpty: sleepEmpty, devices: [], devicesEmpty: devicesEmpty,
        advice: ResourcePageContent.Advice(title: title, text: "Made up."), selected: nil, detail: nil,
        healthFailed: healthFailed)
}

@MainActor
@Test func everyBatteryStateDraws() throws {
    let healthy = page(
        title: "Battery: healthy",
        tiles: [
            .init(label: "Capacity", value: "88%", note: "of when new"),
            .init(label: "Charge cycles", value: "214", note: "so far"),
            .init(label: "Charge limit", value: "80%", note: "set in macOS"),
        ],
        energy: [
            BatteryPageContent.EnergyRow(
                id: "Browser", name: "Browser", note: "using energy now", rank: "High", percent: 100)
        ])
    let worn = page(title: "Battery: service recommended")
    let none = page(title: "Battery: no built-in battery")
    let failed = page(title: "Battery: could not check", healthFailed: "Nothing was changed.")
    let screens = [healthy, worn, none, failed]
    var images: [Data] = []
    for content in screens {
        let image = try render(BatteryPageView(content: content, send: { _ in }), name: titleKey(content))
        images.append(image)
    }
    #expect(Set(images).count == images.count)
}

private func titleKey(_ content: BatteryPageContent) -> String {
    content.title.replacingOccurrences(of: " ", with: "-")
}
