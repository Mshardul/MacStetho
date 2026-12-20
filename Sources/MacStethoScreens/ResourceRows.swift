import Foundation
import MacStethoCore

/// The list and the detail panel of a ready Processor or Memory page.
extension ResourceSource {
    typealias Row = ResourcePageContent.Row
    typealias Detail = ResourcePageContent.Detail
    typealias Fact = ResourcePageContent.Fact

    private static let serverPrefix = "memory.devServer."
    private static let systemNote = "I do not touch it. It is part of macOS, not an app."

    /// The lines of the list. On the Processor page, what is flagged comes first.
    var pageRows: [Row] {
        let ordered = kind == .processor ? rows.filter(isFlagged) + rows.filter { !isFlagged($0) } : rows
        return ordered.map(row)
    }

    /// The panel for the row with this id, if there is one.
    func detail(picked: String?) -> Detail? {
        guard let picked, let found = rows.first(where: { $0.id == picked }) else { return nil }
        return kind == .processor ? processorDetail(found) : memoryDetail(found)
    }

    private func row(_ row: ResourceRow) -> Row {
        let isIgnored = isIgnored(row)
        return Row(
            id: row.id, name: row.name, note: note(row), value: value(row), fraction: fraction(row),
            tone: isFlagged(row) ? tone(row) : .normal, isIgnored: isIgnored)
    }

    private func tone(_ row: ResourceRow) -> ResourcePageContent.Tone {
        if kind == .memory { return .bad }
        return shown.first { $0.id == findingID(of: row) }?.level == .serious ? .bad : .warning
    }

    private func value(_ row: ResourceRow) -> String {
        if kind == .processor { return row.percent.map(Format.percent) ?? "" }
        return row.bytes.map { Format.memoryAmount(Double($0)) } ?? ""
    }

    private func fraction(_ row: ResourceRow) -> Double {
        let share: Double
        if kind == .processor {
            share = (row.percent ?? 0) / 100
        } else if let bytes = row.bytes, let total = reading("totalBytes"), total > 0 {
            share = Double(bytes) / total
        } else {
            share = 0
        }
        return min(max(share, 0), 1)
    }

    /// What the row says under its name.
    private func note(_ row: ResourceRow) -> String {
        if isFlagged(row) {
            if row.ownerIsRunning == false, let owner = row.ownerName { return "\(owner) is closed" }
            if isServer(row), let port = row.port {
                return "running for \(Format.days(seconds: row.runningSeconds)), port \(port)"
            }
        }
        return owner(row) ?? ""
    }

    private func isServer(_ row: ResourceRow) -> Bool {
        findingID(of: row)?.hasPrefix(Self.serverPrefix) ?? false
    }

    /// The app it belongs to, or "part of macOS".
    private func owner(_ row: ResourceRow) -> String? {
        row.isSystem ? "part of macOS" : row.ownerName
    }

    private func processorDetail(_ row: ResourceRow) -> Detail {
        let isLeftover = isFlagged(row) && row.ownerIsRunning == false
        var facts = belongs(row) + [Fact(label: "Running since", value: since(row))]
        facts.append(Fact(label: "Processor now", value: row.percent.map(Format.percent) ?? "Not read"))
        if let average = row.averagePercentSinceStart {
            facts.append(Fact(label: "Average since start", value: Format.percent(average)))
        }
        let words = processorWords(row, isLeftover: isLeftover)
        let mark = tag(row, flagged: isLeftover ? "Left behind" : "Stuck")
        return Detail(
            title: row.name, tag: mark?.text, tagTone: mark?.tone ?? .normal, why: words.why, note: words.note,
            facts: facts, isSystem: row.isSystem, links: links(row))
    }

    /// Ways to the Processes page. A forgotten server also gets the Ports list, where it listens.
    private func links(_ row: ResourceRow) -> [ResourcePageContent.Link] {
        let process = ResourcePageContent.Link.showInProcesses(name: row.name, startedAt: row.startedAt)
        return isServer(row) ? [.showPorts, process] : [process]
    }

    private func processorWords(_ row: ResourceRow, isLeftover: Bool) -> (why: String, note: String) {
        let owner = row.ownerName ?? "its app"
        if row.isSystem { return ("Part of macOS.", Self.systemNote) }
        if isLeftover {
            return (
                "A part of \(owner) that kept running after you closed the app.",
                "It kept using the processor, though \(owner) is closed. That drains the battery."
            )
        }
        let why = row.ownerName.map { "A part of \($0)." } ?? "I could not tell which app it belongs to."
        if isFlagged(row) {
            return (why, "It stayed high in every one of my checks. That drains the battery and warms the Mac.")
        }
        if isIgnored(row) { return (why, "I found it high, and you asked me to leave it alone.") }
        return (why, row.percent.map { "It is at \(Format.percent($0)) now." } ?? "")
    }

    private func memoryDetail(_ row: ResourceRow) -> Detail {
        let amount = row.bytes.map { Format.memoryAmount(Double($0)) } ?? "Not read"
        var facts = belongs(row) + [Fact(label: "Memory now", value: amount)]
        facts.append(Fact(label: "Running for", value: Format.days(seconds: row.runningSeconds)))
        if let port = row.port { facts.append(Fact(label: "Port", value: String(port))) }
        let words = memoryWords(row, amount: amount)
        let mark = tag(row, flagged: "Dev server")
        return Detail(
            title: row.name, tag: mark?.text, tagTone: mark?.tone ?? .normal, why: words.why, note: words.note,
            facts: facts, isSystem: row.isSystem, links: links(row))
    }

    private func memoryWords(_ row: ResourceRow, amount: String) -> (why: String, note: String) {
        if row.isSystem { return ("Part of macOS.", Self.systemNote) }
        if isServer(row), let port = row.port {
            let days = Format.days(seconds: row.runningSeconds)
            return (
                "It is running for \(days), holding \(amount), port \(port).",
                "Nothing here shows whether anything uses it."
            )
        }
        return (row.ownerName.map { "A part of \($0)." } ?? "I could not tell which app it belongs to.", "")
    }

    /// The tag of the panel and how it is coloured: part of macOS and ignored are quiet, what is flagged is not.
    private func tag(_ row: ResourceRow, flagged: String) -> (text: String, tone: ResourcePageContent.Tone)? {
        if row.isSystem { return ("Part of macOS", .normal) }
        if isIgnored(row) { return ("Ignored", .normal) }
        return isFlagged(row) ? (flagged, tone(row)) : nil
    }

    private func belongs(_ row: ResourceRow) -> [Fact] {
        if row.isSystem { return [Fact(label: "Belongs to", value: "macOS")] }
        guard let name = row.ownerName else { return [] }
        let closed = row.ownerIsRunning == false ? ", closed" : ""
        return [Fact(label: "Belongs to", value: name + closed)]
    }

    /// The time it started, with the day if it was not today.
    private func since(_ row: ResourceRow) -> String {
        guard let takenAt else { return "Not read" }
        let started = takenAt.addingTimeInterval(-row.runningSeconds)
        let sameDay =
            Format.date(started, "yyyy-MM-dd", in: timeZone) == Format.date(takenAt, "yyyy-MM-dd", in: timeZone)
        return Format.date(started, sameDay ? "HH:mm" : "d MMM, HH:mm", in: timeZone)
    }
}
