import Foundation
import MacStethoCollector
import MacStethoCore
import MacStethoHistory
import MacStethoScreens
import MacStethoSettings
import Testing

private final class AskFakes: @unchecked Sendable {
    var now = Date(timeIntervalSince1970: 1_800_000_000)
    var delivered: [Problem] = []
}

private struct AskSampler: LightSampling {
    func sample() async -> LightSample {
        LightSample(
            takenAt: Date(timeIntervalSince1970: 1_800_000_000), wholeMacPercent: 5,
            memoryUsedBytes: 8_000_000_000, memoryTotalBytes: 16_000_000_000, swapUsedBytes: 0, pressureLevel: 0,
            diskFreeBytes: 200_000_000_000, diskTotalBytes: 500_000_000_000)
    }
}

private struct AskProcesses: ProcessSampling {
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples {
        ProcessSamples(samples: [[], [], []], coreCount: 8, takenAt: Date(timeIntervalSince1970: 1_800_000_000))
    }
}

private struct AskDelivery: AlertDelivering {
    let fakes: AskFakes
    func deliver(_ problem: Problem) async { fakes.delivered.append(problem) }
}

private struct AskCost: OwnCostReader {
    func read() -> OwnCost { OwnCost(residentBytes: 30_000_000, processorSeconds: 0) }
}

private struct AskLogin: LoginControlling {
    var state: LoginState { .off }
    func set(_ isOn: Bool) throws {}
}

private struct AskPermission: AlertPermissionControlling {
    func current() async -> AlertPermission { .notAsked }
    func request() async -> AlertPermission { .allowed }
}

@MainActor @Test func theFirstNewStartupAlertAsksToSpeakUp() async {
    let fakes = AskFakes()
    let startup = FakeStartup()
    let seen = InMemoryStartupSeenStore(StartupSeen(baselineTaken: true, labelsOn: []))
    let rules = AlertRules()
    let judge = ProblemJudge(limits: .default, diskLevel: { _ in nil }, stuck: { _ in [] })
    let collector = Collector(
        sampler: AskSampler(), processes: AskProcesses(), store: InMemoryHistoryStore(),
        deliverer: AskDelivery(fakes: fakes), ownCost: AskCost(), judge: judge, settings: .default,
        muted: { rules.muted() }, enabled: { rules.enabled() }, startup: startup, seen: seen)
    let scan = makeModel(startup: startup)
    let background = BackgroundModel(
        scan: scan, collector: collector, rules: rules, login: AskLogin(), permissions: AskPermission(),
        now: { fakes.now })
    await background.start()
    scan.send(.skipOnboarding)
    scan.send(.setMonitoring(true))
    await background.wait()
    _ = await background.tick(CollectorContext())
    #expect(!fakes.delivered.isEmpty)
    #expect(scan.content().background.asksAboutAlerts)
}
