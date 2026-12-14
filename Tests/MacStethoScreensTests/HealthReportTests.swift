import Foundation
import MacStethoCore
import MacStethoScreens
import Testing

private struct ReportCheck: Check {
    var id = "diskSpace"
    var area = Area.disk
    let name: StaticString = "disk space"

    func collect() async throws -> Int { 0 }

    func judge(_ facts: Int) -> [Finding] { [] }
}

private let diskLine = ReportLine(
    label: "Disk",
    parts: [.gigabytes(15e9, .down), .words("GB free of"), .gigabytes(256e9, .toNearestOrAwayFromZero)])

private func input(outcome: CheckOutcome = .checked([])) -> HealthReport.Input {
    let lines = if case .checked = outcome { [diskLine] } else { [ReportLine]() }
    let result = CheckResult(checkID: "diskSpace", area: .disk, outcome: outcome, report: lines)
    return HealthReport.Input(
        results: CheckupResults(results: [result]), checks: [ReportCheck()], disabled: [],
        checkedAt: Date(timeIntervalSince1970: 1_797_244_200),
        machine: Machine(chip: "Apple M1", memoryBytes: 8_589_934_592), ignored: 1,
        timeZone: .gmt)
}

private func line(_ label: String, in text: String) -> String? {
    text.split(separator: "\n").map(String.init).first { $0.hasPrefix(label) }
}

@Test func theReportMatchesTheSpec() {
    #expect(
        HealthReport.text(input()) == """
            MacStetho health report
            Ask: rank the fixes, give risk and how to undo each.
            Say "not sure" where data is missing.

            Checked      2026-12-14 10:30
            Machine      Apple M1, 8 GB
            Disk         15 GB free of 256

            Not checked  processor, memory, battery, network, apps, startup (not built yet)
            Ignored      1 finding
            """)
}

@Test func privateNamesNeverReachTheReport() {
    let finding = Finding(
        id: "Zebra", area: .disk, level: .serious, title: "Zebra", explanation: "Zebra",
        metrics: [Metric(name: "Zebra", value: 1, unit: .bytes)],
        actions: [Action(id: "Zebra", title: "Zebra", risk: .risky)])
    let result = CheckResult(
        checkID: "Zebra", area: .disk, outcome: .checked([finding]),
        readings: [Metric(name: "Zebra", value: 1, unit: .bytes)])
    let text = HealthReport.text(
        HealthReport.Input(
            results: CheckupResults(results: [result]), checks: [ReportCheck(id: "Zebra")],
            disabled: ["Zebra folder"], checkedAt: nil, machine: nil, ignored: 0))
    #expect(!text.contains("Zebra"))
}

private let reasons: [(CouldNotCheckReason, String)] = [
    (.permissionDenied, "no permission"), (.unavailable, "could not be read"), (.failed, "failed"),
]

@Test(arguments: reasons)
func eachReasonIsNamed(reason: CouldNotCheckReason, words: String) {
    let text = HealthReport.text(input(outcome: .couldNotCheck(reason)))
    #expect(line("Not checked", in: text)?.hasPrefix("Not checked  disk space (\(words)); processor") == true)
    #expect(line("Disk ", in: text) == nil)
}

@Test func nothingRunClaimsNothing() {
    let text = HealthReport.text(
        HealthReport.Input(
            results: CheckupResults(results: []), checks: [ReportCheck()], disabled: ["diskSpace"],
            checkedAt: nil, machine: nil, ignored: 0))
    #expect(line("Checked", in: text) == "Checked      nothing was run")
    #expect(line("Machine", in: text) == "Machine      could not be read")
    #expect(line("Not checked", in: text)?.contains("disk space (switched off)") == true)
    #expect(line("Disk ", in: text) == nil)
}
