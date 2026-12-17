import Foundation
import MacStethoCore
import Testing

private struct PrivateError: Error {
    let path = "/private/made-up/Secret Project"
}

private struct FailingCheck: Check {
    let error: any Error
    let id = "failing"
    let area = Area.disk
    let name: StaticString = "failing"

    func collect() async throws -> Int { throw error }

    func judge(_ facts: Int) -> [Finding] { [] }
}

@Test func resultsSurviveWritingOutAndReadingBack() throws {
    let finding = Finding(
        id: "a.b", area: .disk, level: .serious, title: "Made up", explanation: "Made up.",
        metrics: [Metric(name: "freeBytes", value: 5, unit: .bytes)],
        actions: [Action(id: "x", title: "Made up", risk: .careful)])
    let results = CheckupResults(results: [
        CheckResult(checkID: "a", area: .disk, outcome: .checked([finding])),
        CheckResult(checkID: "b", area: .memory, outcome: .couldNotCheck(.unavailable)),
    ])
    let data = try JSONEncoder().encode(results)
    #expect(try JSONDecoder().decode(CheckupResults.self, from: data) == results)
}

@Test func detailsAreNeverSaved() throws {
    let row = ResourceRow(
        id: "1", name: "Made Up Helper", ownerName: "Made Up App", ownerIsRunning: false, isSystem: false,
        percent: 95, averagePercentSinceStart: 40, bytes: 1_000, runningSeconds: 60, port: 8080,
        findingID: nil)
    let result = CheckResult(
        checkID: "a", area: .processor, outcome: .checked([]),
        details: ResourceDetails(rows: [row], takenAt: Date(timeIntervalSince1970: 0)))
    #expect(result.details != nil)
    let data = try JSONEncoder().encode(result)
    let text = try #require(String(data: data, encoding: .utf8))
    #expect(!text.contains("Made Up Helper"))
    #expect(!text.contains("Made Up App"))
    #expect(try JSONDecoder().decode(CheckResult.self, from: data).details == nil)
}

@Test(arguments: [
    (ReadError.permissionDenied as any Error, CouldNotCheckReason.permissionDenied),
    (ReadError.unavailable, .unavailable),
    (PrivateError(), .failed),
])
func failureBecomesAFixedReason(error: any Error, reason: CouldNotCheckReason) async throws {
    let result = await FailingCheck(error: error).run()
    #expect(result.outcome == .couldNotCheck(reason))
    let text = try #require(String(data: JSONEncoder().encode(result), encoding: .utf8))
    #expect(!text.contains("Secret Project"))
}
