import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings
import Testing

@testable import MacStethoScreens

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func trafficPoint(minutesAgo: Double, receive: Double, send: Double) -> HistoryPoint {
    HistoryPoint(
        takenAt: start.addingTimeInterval(-minutesAgo * 60),
        readings: [
            HistoryReading(checkID: "network", name: "receiveRate", value: receive, unit: .bytes),
            HistoryReading(checkID: "network", name: "sendRate", value: send, unit: .bytes),
        ], processes: [])
}

@Test func theNetworkGraphStaysEmptyBelowTheMinimumPoints() {
    let two = [
        trafficPoint(minutesAgo: 15, receive: 1_000_000, send: 200_000),
        trafficPoint(minutesAgo: 0, receive: 2_400_000, send: 800_000),
    ]
    let empty = TrendGraph.network(points: two, limits: .default)
    #expect(empty.dots.isEmpty)
    #expect(empty.emptyMessage == "I need at least 3 checkups to draw this. I have 2.")
    let three = two + [trafficPoint(minutesAgo: 30, receive: 800_000, send: 100_000)]
    let drawn = TrendGraph.network(points: three, limits: .default)
    #expect(drawn.dots.count == 3)
    #expect(drawn.emptyMessage == nil)
}
