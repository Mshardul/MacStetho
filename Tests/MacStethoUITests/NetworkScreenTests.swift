import Foundation
import MacStethoCore
import MacStethoScreens
import Testing

@testable import MacStethoUI

private let noGraph = TrendGraph(
    title: "Network use", yLabels: ["4 MB/s", "0"], dots: [],
    emptyMessage: "I need at least 3 checkups to draw this. I have 1.")

private let drawnGraph = TrendGraph(
    title: "Network use", yLabels: ["4 MB/s", "0"],
    dots: (0..<6).map {
        TrendGraph.Dot(date: Date(timeIntervalSince1970: Double($0) * 3_600), fraction: Double($0) / 6)
    },
    emptyMessage: nil)

private let browser = NetworkPageContent.Row(
    id: "Browser", name: "Browser", note: "using it now", value: "1.8 GB", percent: 100)
private let helper = NetworkPageContent.Row(
    id: "Photo tool", name: "Photo tool", note: "about 640 MB after it closed", value: "640 MB", percent: 36,
    tone: .warning)

private func page(
    title: String, subtitle: String = "Made up.", graph: TrendGraph = noGraph, rows: [NetworkPageContent.Row] = [],
    empty: String? = nil, advice: String = "Who used the network", selected: String? = nil,
    detail: ResourcePageContent.Detail? = nil, mood: Mood = .content, needsCheck: Bool = false,
    failed: Bool = false
) -> NetworkPageContent {
    NetworkPageContent(
        state: .ready, title: title, subtitle: subtitle, graph: graph, listHeading: "Using the network today",
        rows: rows, emptyMessage: empty, advice: ResourcePageContent.Advice(title: advice, text: "Made up."),
        selected: selected, detail: detail, mood: mood, needsCheck: needsCheck, showsReadAgain: true, failed: failed)
}

private func detail(connections: String) -> ResourcePageContent.Detail {
    ResourcePageContent.Detail(
        title: "Browser", tag: nil, why: "A web browser.", note: "",
        facts: [ResourcePageContent.Fact(label: "Connections", value: connections)], isSystem: false,
        links: [.showInProcesses(name: "Browser", startedAt: nil)])
}

@MainActor
private func drawn(_ screens: [(String, NetworkPageContent)]) throws -> Bool {
    var images: [Data] = []
    for (name, content) in screens {
        images.append(try render(NetworkPageView(content: content, send: { _ in }), name: "network-\(name)"))
    }
    return Set(images).count == images.count
}

@MainActor
@Test func everyNetworkListStateDraws() throws {
    let title = "Network: 2.4 MB/s down"
    let screens: [(String, NetworkPageContent)] = [
        ("per-app", page(title: title, graph: drawnGraph, rows: [browser])),
        (
            "picked",
            page(
                title: title, graph: drawnGraph, rows: [browser], selected: "Browser",
                detail: detail(connections: "203.0.113.7:443"))
        ),
        (
            "no-connection",
            page(
                title: title, rows: [browser], selected: "Browser",
                detail: detail(connections: "No connection right now."))
        ),
        (
            "not-checked",
            page(title: title, rows: [browser], advice: "I have not checked the network yet", needsCheck: true)
        ),
        ("incomplete-day", page(title: title, rows: [browser], advice: "I was not watching all day")),
        ("leftover", page(title: title, rows: [browser, helper], advice: "A helper kept using it", mood: .worried)),
        ("no-traffic", page(title: title, empty: "I have recorded no network use today.")),
        ("monitoring-off", page(title: title, rows: [browser], advice: "Monitoring is off")),
    ]
    #expect(try drawn(screens))
}

@MainActor
@Test func everyNetworkCouldNotCheckStateDraws() throws {
    let title = "Network: could not check"
    let screens: [(String, NetworkPageContent)] = [
        (
            "permission",
            page(
                title: title, subtitle: "Nothing was changed.", empty: "Could not check. I was not allowed to read it.",
                advice: "I could not check the network", mood: .puzzled, needsCheck: true, failed: true)
        ),
        (
            "failed",
            page(
                title: title, subtitle: "Nothing was changed.", empty: "Could not check. I could not read it.",
                advice: "I could not check the network", mood: .puzzled, needsCheck: true, failed: true)
        ),
    ]
    #expect(try drawn(screens))
}
