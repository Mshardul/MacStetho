import Foundation
import MacStethoCore
import MacStethoEngine
import MacStethoSettings
import ProcessorCheck
import Testing

private struct FakeReader: ProcessSampling {
    let facts: ProcessSamples

    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples { facts }
}

private struct RefusedReader: ProcessSampling {
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples { throw ReadError.permissionDenied }
}

private struct SlowReader: ProcessSampling {
    func sample(count: Int, spacing: Duration) async throws -> ProcessSamples {
        try await Task.sleep(for: .seconds(60))
        throw ReadError.unavailable
    }
}

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func process(
    _ name: String, number: Int32 = 1, owner: OwnerApp = .none, isSystem: Bool = false, percent: Double
) -> ProcessReading {
    ProcessReading(
        id: number, startedAt: now.addingTimeInterval(-3600), name: name, owner: owner, isSystem: isSystem,
        processorPercent: percent, cpuSeconds: 1800, memoryBytes: 100_000_000, listeningPorts: [])
}

private func facts(_ samples: [[ProcessReading]]) -> ProcessSamples {
    ProcessSamples(samples: samples, coreCount: 8, takenAt: now)
}

private func run(_ samples: [[ProcessReading]]) async -> CheckResult {
    await ProcessorCheck(reader: FakeReader(facts: facts(samples)), limits: .default).run()
}

private func findings(_ result: CheckResult) -> [Finding] {
    guard case .checked(let found) = result.outcome else { return [] }
    return found
}

private let closedPhotoTool = OwnerApp.app(name: "Photo tool", isRunning: false)

@Test func stuckHelperIsNamedWithItsOwner() async throws {
    let helper = process("Photo tool helper", owner: closedPhotoTool, percent: 97)
    let found = findings(await run(Array(repeating: [helper], count: 5)))
    let finding = try #require(found.first)
    #expect(found.count == 1 && finding.actions.isEmpty)
    #expect(finding.level == .serious)
    #expect(finding.id == "processor.stuck.Photo tool helper")
    #expect(finding.title.contains("Photo tool"))
}

@Test func stuckProcessesCarryTheirStartTimeAndFollowTheFindings() {
    let helper = process("Photo tool helper", number: 1, owner: closedPhotoTool, percent: 97)
    let sameName = process("Photo tool helper", number: 2, percent: 96)
    let burst = process("Burst", number: 3, percent: 99)
    let quiet = process("Burst", number: 3, percent: 2)
    let system = process("Windowserver", number: 4, isSystem: true, percent: 99)
    let check = ProcessorCheck(reader: FakeReader(facts: facts([])), limits: .default)
    let samples = [[helper, sameName, burst, system], [helper, sameName, quiet, system]]
    let stuck = check.stuckProcesses(in: facts(samples + samples + [samples[0]]))
    #expect(stuck.count == 1)
    #expect(stuck.first?.name == "Photo tool helper")
    #expect(stuck.first?.startedAt == now.addingTimeInterval(-3600))
    #expect(stuck.first?.ownerName == "Photo tool")
    #expect(stuck.first?.id.contains("/") == false)
}

@Test func burstInOneSampleIsNotStuck() async {
    let quiet = process("Photo tool helper", percent: 2)
    let burst = process("Photo tool helper", percent: 97)
    let result = await run([[quiet], [quiet], [burst], [quiet], [quiet]])
    #expect(result.outcome == .checked([]))
}

@Test(arguments: [OwnerApp.unknown, OwnerApp.none])
func unknownOwnerIsNeverLeftover(owner: OwnerApp) async {
    let helper = process("Photo tool helper", owner: owner, percent: 12)
    let result = await run(Array(repeating: [helper], count: 5))
    #expect(result.outcome == .checked([]))
}

@Test func systemProcessIsNeverFlagged() async {
    let system = process("Photo tool", owner: closedPhotoTool, isSystem: true, percent: 99)
    let result = await run(Array(repeating: [system], count: 5))
    #expect(result.outcome == .checked([]))
}

@Test func impossibleFiguresCouldNotCheck() async {
    let busy = process("Photo tool", percent: 50)
    let broken = process("Photo tool", percent: .nan)
    let twoSamples = await run([[busy], [busy]])
    let noProcesses = await run(Array(repeating: [], count: 5))
    let notANumber = await run(Array(repeating: [broken], count: 5))
    for result in [twoSamples, noProcesses, notANumber] {
        #expect(result.outcome == .couldNotCheck(.unavailable))
    }
}

@Test func refusedReadIsCouldNotCheck() async {
    let result = await ProcessorCheck(reader: RefusedReader(), limits: .default).run()
    #expect(result.outcome == .couldNotCheck(.permissionDenied))
}

@Test func nothingPersonalInResults() async {
    let stuck = process("Busy tool", number: 1, percent: 95)
    let leftover = process("Photo tool helper", number: 2, owner: closedPhotoTool, percent: 15)
    let both = process("Photo tool agent", number: 3, owner: closedPhotoTool, percent: 99)
    let result = await run(Array(repeating: [stuck, leftover, both], count: 5))
    let found = findings(result)
    #expect(found.count == 3)
    let words = found.flatMap { [$0.id, $0.title, $0.explanation] }
    #expect(words.allSatisfy { !$0.contains("/") })
    #expect(result.report.count == 1)
    #expect(result.report.allSatisfy { !"\($0.label)".contains("/") })
    let expected: [ReportLine.Part] = [
        .words("busiest process"), .percent(99), .words("and"), .count(2), .words("stuck"),
    ]
    #expect(result.report.first?.parts == expected)
}

@Test func stopEndsSamplingAtOnce() async throws {
    let engine = CheckupEngine(checks: [ProcessorCheck(reader: SlowReader(), limits: .default)])
    let running = Task { await engine.run() }
    try await Task.sleep(for: .milliseconds(100))
    let stopped = ContinuousClock.now
    await engine.stop()
    #expect(await running.value == nil)
    #expect(ContinuousClock.now - stopped < .seconds(2))
    for _ in 0..<40 where await !engine.stillRunning.isEmpty {
        try await Task.sleep(for: .milliseconds(50))
    }
    #expect(await engine.stillRunning.isEmpty)
}
