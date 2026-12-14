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

    func collect() async throws -> Int { throw error }

    func judge(_ facts: Int) -> [Finding] { [] }
}

@Test func metricsAreNotShareableUnlessSaid() {
    #expect(!Metric(name: "freeBytes", value: 1, unit: .bytes).isShareable)
}

@Test func resultsSurviveWritingOutAndReadingBack() throws {
    let finding = Finding(
        id: "a.b", area: .disk, level: .serious, explanation: "Made up.",
        metrics: [Metric(name: "freeBytes", value: 5, unit: .bytes, isShareable: true)],
        actions: [Action(id: "x", title: "Made up", risk: .careful)])
    let results = CheckupResults(results: [
        CheckResult(checkID: "a", area: .disk, outcome: .checked([finding])),
        CheckResult(checkID: "b", area: .memory, outcome: .couldNotCheck(.unavailable)),
    ])
    let data = try JSONEncoder().encode(results)
    #expect(try JSONDecoder().decode(CheckupResults.self, from: data) == results)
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
