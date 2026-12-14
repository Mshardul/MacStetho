import DiskSpaceCheck
import MacStethoCore
import MacStethoSettings
import Testing

private struct FakeReader: DiskSpaceReading {
    let space: DiskSpace

    func startupDiskSpace() async throws -> DiskSpace { space }
}

private let gigabyte: Int64 = 1_000_000_000

private func outcome(free: Int64, total: Int64, limits: DiskSpaceLimits = .default) async -> CheckOutcome {
    let reader = FakeReader(space: DiskSpace(freeBytes: free, totalBytes: total))
    return await DiskSpaceCheck(reader: reader, limits: limits).run().outcome
}

private func level(_ outcome: CheckOutcome) -> Level? {
    guard case .checked(let findings) = outcome else { return nil }
    return findings.first?.level
}

private let gigabyteCases: [(Int64, Level?)] = [
    (30_000_000_001, nil), (30_000_000_000, nil), (29_999_999_999, .needsAttention),
    (10_000_000_001, .needsAttention), (10_000_000_000, .needsAttention), (9_999_999_999, .serious),
    (0, .serious),
]

@Test(arguments: gigabyteCases)
func gigabyteLimits(free: Int64, expected: Level?) async {
    #expect(level(await outcome(free: free, total: 500 * gigabyte)) == expected)
}

private let percentCases: [(Int64, Level?)] = [
    (151, nil), (150, nil), (149, .needsAttention), (50, .needsAttention), (49, .serious),
]

@Test(arguments: percentCases)
func percentLimits(freeOfThousand: Int64, expected: Level?) async {
    let limits = DiskSpaceLimits(percent: Thresholds(needsAttention: 15, serious: 5))
    let result = await outcome(free: freeOfThousand * gigabyte, total: 1000 * gigabyte, limits: limits)
    #expect(level(result) == expected)
}

@Test func eitherUnitTriggers() async {
    let limits = DiskSpaceLimits(
        gigabytes: Thresholds(needsAttention: 30, serious: 10),
        percent: Thresholds(needsAttention: 15, serious: 5))
    #expect(level(await outcome(free: 100 * gigabyte, total: 1000 * gigabyte, limits: limits)) == .needsAttention)
    #expect(level(await outcome(free: 8 * gigabyte, total: 100 * gigabyte, limits: limits)) == .serious)
}

@Test func theDiskCheckReportsFreeAndTotalSpace() async {
    let reader = FakeReader(space: DiskSpace(freeBytes: 15 * gigabyte, totalBytes: 256 * gigabyte))
    let check = DiskSpaceCheck(reader: reader, limits: .default)
    #expect("\(check.name)" == "disk space")
    let expected = ReportLine(
        label: "Disk",
        parts: [.gigabytes(15e9, .down), .words("GB free of"), .gigabytes(256e9, .toNearestOrAwayFromZero)])
    #expect(await check.run().report == [expected])
}

@Test func findingHasAStableIdentityAndNumbers() async throws {
    guard case .checked(let findings) = await outcome(free: gigabyte, total: 500 * gigabyte) else {
        Issue.record("not checked")
        return
    }
    let finding = try #require(findings.first)
    #expect(findings.count == 1 && finding.id == "diskSpace.startupDisk" && finding.actions.isEmpty)
    #expect(finding.metrics.map(\.name) == ["freeBytes", "totalBytes"])
}

@Test(arguments: [(0, 0), (-1, 100), (5, -100), (600, 500)] as [(Int64, Int64)])
func impossibleFiguresCannotBeChecked(free: Int64, total: Int64) async {
    #expect(await outcome(free: free, total: total) == .couldNotCheck(.unavailable))
}

@Test func aHealthyDiskStillReportsItsNumbers() async {
    let reader = FakeReader(space: DiskSpace(freeBytes: 98 * gigabyte, totalBytes: 256 * gigabyte))
    let result = await DiskSpaceCheck(reader: reader, limits: .default).run()
    #expect(result.outcome == .checked([]))
    #expect(result.readings.map(\.name) == ["freeBytes", "totalBytes"])
    #expect(result.readings.map(\.value) == [98e9, 256e9])
}

@Test func impossibleFiguresGiveNoReadings() async {
    let reader = FakeReader(space: DiskSpace(freeBytes: -1, totalBytes: 100))
    #expect(await DiskSpaceCheck(reader: reader, limits: .default).run().readings.isEmpty)
}

@Test func senselessLimitsCannotBeCheckedAgainst() async {
    let result = await outcome(free: gigabyte, total: 500 * gigabyte, limits: DiskSpaceLimits())
    #expect(result == .couldNotCheck(.unavailable))
}
