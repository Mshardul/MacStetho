import Foundation
import MacStethoCore
import MacStethoScreens
import Testing

private struct ReportCheck: Check {
    var id = "diskSpace"
    var area = Area.disk
    var name: StaticString = "disk space"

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

private let chromeName = "Google Chrome Helper (Renderer)"

private func processorResult() -> CheckResult {
    let name = chromeName
    let row = ResourceRow(
        id: "1", name: name, ownerName: "Google Chrome", ownerIsRunning: true, isSystem: false, percent: 97,
        averagePercentSinceStart: nil, bytes: nil, runningSeconds: 60, port: nil, findingID: "processor.stuck.\(name)")
    let finding = Finding(
        id: "processor.stuck.\(name)", area: .processor, level: .needsAttention, title: name, explanation: name)
    return CheckResult(
        checkID: "processor", area: .processor, outcome: .checked([finding]),
        report: [
            ReportLine(
                label: "Processor",
                parts: [.words("busiest process"), .percent(97), .words("and"), .count(1), .words("stuck")])
        ],
        details: ResourceDetails(rows: [row], takenAt: Date(timeIntervalSince1970: 0)))
}

@Test func reportListsTheNewAreasWithoutNames() {
    let processor = processorResult()
    let memory = CheckResult(
        checkID: "memory", area: .memory, outcome: .checked([]),
        report: [
            ReportLine(
                label: "Memory",
                parts: [.memoryGigabytes(6.3 * 1_073_741_824, .toNearestOrEven), .words("GB used")])
        ])
    let text = HealthReport.text(
        HealthReport.Input(
            results: CheckupResults(results: [processor, memory]),
            checks: [
                ReportCheck(id: "processor", area: .processor, name: "processor"),
                ReportCheck(id: "memory", area: .memory, name: "memory"),
            ], disabled: [], checkedAt: nil, machine: nil, ignored: 0))
    #expect(line("Processor", in: text) == "Processor    busiest process 97% and 1 stuck")
    #expect(line("Memory", in: text) == "Memory       6 GB used")
    #expect(line("Not checked", in: text) == "Not checked  disk, battery, network, apps, startup (not built yet)")
    #expect(!text.contains("Chrome"))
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
