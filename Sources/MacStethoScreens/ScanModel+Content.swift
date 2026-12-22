import Foundation

/// The parts of what the window shows that are worked out from the model's state.
extension ScanModel {
    var phase: Phase {
        switch stage {
        case .welcome: .welcome
        case .checking(let progress): .checking(progress: progress)
        case .home:
            lastRun.map {
                .home(
                    $0.home(
                        ignored, sleepFindings: background?.collected.sleepFindings ?? [],
                        leftoverFindings: background?.collected.leftoverFindings ?? []
                    )
                    .faced(following: choices.current.moodFollowsMac))
            } ?? .welcome
        }
    }

    func resourcePage(_ page: Page) -> ResourcePageContent {
        var isChecking = false
        if case .checking = stage { isChecking = true }
        return ResourcePageContent(
            page: page, run: lastRun, isChecking: isChecking, list: ignored, picked: navigation.picked, now: now(),
            moodFollows: choices.current.moodFollowsMac, graph: graph(for: page))
    }

    /// The Processes page from the reading held, the last checkup's leftover findings and the saved checkups.
    var processesPage: ProcessesPageContent {
        let prefix = "processor.leftover."
        let ids = (lastRun?.findings ?? []).map(\.id).filter { $0.hasPrefix(prefix) }
        let leftovers = Set(ids.map { String($0.dropFirst(prefix.count)) })
        return ProcessesContent.page(
            snapshot: processes.snapshot, phase: processes.phase, navigation: navigation.processes,
            limits: settings.processes, now: now(), leftovers: leftovers, history: history.points,
            historyLimits: settings.history)
    }

    /// The Startup page from the reading held.
    var startupPage: StartupPageContent {
        StartupContent.page(snapshot: startup.snapshot, phase: startup.phase, state: startup.state)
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

    /// The line under the title: the page's own if `pages` holds one (the pages that read a list), else a fixed one.
    func subtitle(pages: [Page: String]) -> String {
        if let own = pages[navigation.page] { return own }
        return switch navigation.page {
        case .scan: scanSubtitle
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
