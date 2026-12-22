import Foundation
import MacStethoCore
import MacStethoSettings

/// Turns network facts into findings, readings, a ranked list and a report line.
enum NetworkJudgement {
    private static let mostFindings = 3
    private static let bytesPerMegabyte = 1_000_000.0
    private static let bytesPerGigabyte = 1_000_000_000.0

    static func findings(_ facts: NetworkFacts, limits: NetworkLimits) -> [Finding] {
        leftovers(in: facts, limits: limits).prefix(mostFindings).map { finding(for: $0) }
    }

    static func readings(_ facts: NetworkFacts, limits: NetworkLimits) -> [Metric] {
        guard let today = facts.ledger.wholeMacToday else { return [] }
        return [
            Metric(name: "receivedTodayBytes", value: Double(today.receivedBytes), unit: .bytes),
            Metric(name: "sentTodayBytes", value: Double(today.sentBytes), unit: .bytes),
            Metric(name: "receiveRate", value: facts.receiveRate, unit: .bytes),
            Metric(name: "sendRate", value: facts.sendRate, unit: .bytes),
            Metric(name: "leftoverCount", value: Double(leftovers(in: facts, limits: limits).count), unit: .count),
            Metric(name: "dayIncomplete", value: facts.dayIncomplete ? 1 : 0, unit: .count),
        ]
    }

    static func reportLines(_ facts: NetworkFacts) -> [ReportLine] {
        guard let today = facts.ledger.wholeMacToday else { return [] }
        let total = Double(today.receivedBytes + today.sentBytes)
        if facts.dayIncomplete {
            return [
                ReportLine(
                    label: "Network",
                    parts: [.decimalGigabytes(total), .words("GB today so far, day incomplete")])
            ]
        }
        return [
            ReportLine(
                label: "Network",
                parts: [
                    .decimalGigabytes(total), .words("GB today,"),
                    .megabytesPerSecond(facts.receiveRate), .words("MB/s down,"),
                    .megabytesPerSecond(facts.sendRate), .words("MB/s up"),
                ])
        ]
    }

    static func details(_ facts: NetworkFacts, limits: NetworkLimits) -> ResourceDetails? {
        let flagged = Set(leftovers(in: facts, limits: limits).prefix(mostFindings).map(\.name))
        let rows = facts.ledger.rows.map { row(for: $0, flagged: flagged.contains($0.name)) }
        return ResourceDetails(rows: rows, takenAt: facts.takenAt)
    }

    private static func leftovers(in facts: NetworkFacts, limits: NetworkLimits) -> [DayLedgerRow] {
        let floor = UInt64(limits.leftoverFloorMegabytes) * 1_000_000
        return facts.ledger.rows.filter { row in
            guard !row.isSystem, row.ownerIsRunning == false, facts.runningOwners.contains(row.name),
                let closed = row.bytesWhileClosed, closed >= floor
            else { return false }
            return true
        }
        .sorted { left, right in
            let leftClosed = left.bytesWhileClosed ?? 0
            let rightClosed = right.bytesWhileClosed ?? 0
            return leftClosed != rightClosed ? leftClosed > rightClosed : left.name < right.name
        }
    }

    private static func finding(for row: DayLedgerRow) -> Finding {
        let helper = helperName(in: row)
        let today = amount(row.receivedBytes + row.sentBytes)
        let closed = amount(row.bytesWhileClosed ?? 0)
        return Finding(
            id: "network.leftover.\(row.name)", area: .network, level: .needsAttention,
            title: "\(helper) is still using the network",
            explanation:
                "\(helper) belongs to \(row.name), which is closed. I recorded \(today) today, about \(closed) "
                + "of that while \(row.name) was closed. You can quit it by hand in Activity Monitor.",
            metrics: [
                Metric(name: "bytesToday", value: Double(row.receivedBytes + row.sentBytes), unit: .bytes),
                Metric(name: "bytesWhileClosed", value: Double(row.bytesWhileClosed ?? 0), unit: .bytes),
            ])
    }

    private static func helperName(in row: DayLedgerRow) -> String {
        row.processNames.first { $0 != row.name } ?? row.processNames.first ?? row.name
    }

    private static func amount(_ bytes: UInt64) -> String {
        if bytes >= 1_000_000_000 {
            return String(format: "%.1f GB", Double(bytes) / bytesPerGigabyte)
        }
        return String(format: "%.0f MB", Double(bytes) / bytesPerMegabyte)
    }

    private static func row(for ledger: DayLedgerRow, flagged: Bool) -> ResourceRow {
        ResourceRow(
            id: ledger.name, name: ledger.name, ownerName: ledger.ownerIsRunning == nil ? nil : ledger.name,
            ownerIsRunning: ledger.ownerIsRunning, isSystem: ledger.isSystem, percent: nil,
            averagePercentSinceStart: nil, bytes: Int64(ledger.receivedBytes + ledger.sentBytes),
            runningSeconds: 0, port: nil, findingID: flagged ? "network.leftover.\(ledger.name)" : nil)
    }
}
