import Foundation
import MacStethoCore

/// What a Processor or Memory page is worked out from: one ready check result.
struct ResourceSource {
    let kind: ResourceKind
    /// The findings that are not ignored.
    let shown: [Finding]
    /// Ids of the ignored findings.
    let hidden: Set<String>
    /// Whether the check found something and every finding is ignored.
    let isAllIgnored: Bool
    let readings: [Metric]
    let rows: [ResourceRow]
    let takenAt: Date?
    let now: Date
    let timeZone: TimeZone

    /// The source for a result of a check that ran. `hidden` holds the ids of ignored findings.
    init(kind: ResourceKind, result: CheckResult, hidden: Set<String>, now: Date, timeZone: TimeZone) {
        var found: [Finding] = []
        if case .checked(let findings) = result.outcome { found = findings }
        self.kind = kind
        shown = found.filter { !hidden.contains($0.id) }
        self.hidden = hidden
        isAllIgnored = shown.isEmpty && !found.isEmpty
        readings = result.readings
        rows = result.details?.rows ?? []
        takenAt = result.details?.takenAt
        self.now = now
        self.timeZone = timeZone
    }

    func reading(_ name: String) -> Double? {
        readings.first { $0.name == name }?.value
    }

    func finding(_ prefix: String) -> Finding? {
        shown.first { $0.id.hasPrefix(prefix) }
    }

    /// The line under the title: how old the facts are.
    var age: String {
        takenAt.map { Format.checkedAgo(seconds: now.timeIntervalSince($0)) } ?? ""
    }

    /// Memory in use of the installed memory, if both were read.
    var memoryUsed: String? {
        guard let used = reading("usedBytes"), let total = reading("totalBytes") else { return nil }
        return Format.memoryUsed(used: used, total: total)
    }

    /// The finding about this row. A finding is about a name, so another process with the same name has it too.
    func findingID(of row: ResourceRow) -> String? {
        if let id = row.findingID { return id }
        let prefixes = ["processor.stuck.", "processor.leftover.", "memory.devServer."]
        return (shown.map(\.id) + hidden.sorted()).first { id in prefixes.contains { id == $0 + row.name } }
    }

    /// Whether the finding about this row is ignored.
    func isIgnored(_ row: ResourceRow) -> Bool {
        findingID(of: row).map(hidden.contains) ?? false
    }

    /// Whether a finding that is not ignored is about this row.
    func isFlagged(_ row: ResourceRow) -> Bool {
        findingID(of: row).map { !hidden.contains($0) } ?? false
    }
}
