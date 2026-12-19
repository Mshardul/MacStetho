import Foundation

/// The parts of what the window shows that are worked out from the model's state.
extension ScanModel {
    var phase: Phase {
        switch stage {
        case .welcome: .welcome
        case .checking(let progress): .checking(progress: progress)
        case .home:
            lastRun.map { .home($0.home(ignored).faced(following: choices.current.moodFollowsMac)) } ?? .welcome
        }
    }

    func resourcePage(_ page: Page) -> ResourcePageContent {
        var isChecking = false
        if case .checking = stage { isChecking = true }
        return ResourcePageContent(
            page: page, run: lastRun, isChecking: isChecking, list: ignored, picked: navigation.picked, now: now(),
            moodFollows: choices.current.moodFollowsMac, graph: graph(for: page))
    }

    var historyContent: HistoryContent {
        HistoryContent(
            keeper: history, keep: choices.current.keepHistory, limits: settings.history, now: now(),
            moodFollows: choices.current.moodFollowsMac)
    }

    private func graph(for page: Page) -> TrendGraph {
        let limits = settings.history
        let message = history.unavailableMessage
        let graph =
            page == .memory
            ? TrendGraph.memory(points: history.points, limits: limits)
            : TrendGraph.processor(points: history.points, limits: limits)
        return graph.saying(message)
    }

    func subtitle(processor: ResourcePageContent, memory: ResourcePageContent) -> String {
        switch navigation.page {
        case .scan: scanSubtitle
        case .processor: processor.subtitle
        case .memory: memory.subtitle
        case .treat: "What the last checkup found."
        case .record where navigation.recordTab == .report:
            "This is the exact text. File, folder, project, tab and site names are never in it."
        case .record: historyContent.subtitle
        default: ""
        }
    }

    private var scanSubtitle: String {
        switch stage {
        case .welcome: return "Nothing has been checked yet."
        case .checking: return "You can keep working."
        case .home:
            let age = lastRun?.checkedAt.map { Format.checkedAgo(seconds: now().timeIntervalSince($0)) }
            return [machine.map(Format.machine), age].compactMap { $0 }.joined(separator: " ")
        }
    }
}
