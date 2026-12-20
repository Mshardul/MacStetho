import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings

/// The panel for the process picked on the Processes page, in the doctor's words.
/// It says what is known and nothing more: never a guess about use, and never an action.
struct ProcessesDetail {
    typealias Detail = ResourcePageContent.Detail
    typealias Fact = ResourcePageContent.Fact

    private static let notShown = ProcessesSource.notShown
    private static let couldNotTell = "I could not tell"
    private static let unknown = "I do not know this one."

    /// Names of processes the last checkup flagged as left behind (finding ids `processor.leftover.<name>`,
    /// with the prefix taken off by the caller). The page never decides this itself.
    let leftovers: Set<String>
    /// The saved checkups, for the memory line.
    let history: [HistoryPoint]
    let historyLimits: HistoryLimits
    /// The reading, for the start time in words and the time now.
    let source: ProcessesSource

    /// The panel for one process.
    func panel(_ process: InventoryProcess) -> Detail {
        let known = KnownProcesses.explanation(name: process.name, owner: process.owner, isSystem: process.isSystem)
        let mark = tag(process, isKnown: known != nil)
        let words = known.map { (why: $0.what, note: $0.why) } ?? unknownWords(process)
        return Detail(
            title: process.name, tag: mark?.text, tagTone: mark?.tone ?? .normal, why: words.why,
            note: words.note, facts: facts(process), isSystem: process.isSystem, extra: memoryLine(process))
    }

    // MARK: Facts

    /// In the order Belongs to, Started by, Running since, Processor now, Memory now, Ports.
    private func facts(_ process: InventoryProcess) -> [Fact] {
        [
            Fact(label: "Belongs to", value: Self.belongsTo(process)),
            Fact(label: "Started by", value: Self.startedBy(process.starter)),
            Fact(label: "Running since", value: source.since(process.startedAt)),
            Fact(label: "Processor now", value: process.processorPercent.map(Format.percent) ?? Self.notShown),
            Fact(
                label: "Memory now",
                value: process.memoryBytes.map { Format.memoryAmount(Double($0)) } ?? Self.notShown),
            Fact(label: "Ports", value: Self.ports(process.listeningPorts)),
        ]
    }

    private static func belongsTo(_ process: InventoryProcess) -> String {
        if process.isSystem { return "macOS" }
        switch process.owner {
        case .app(let name, let isRunning): return isRunning ? name : "\(name), closed"
        case .none: return "no app"
        case .unknown: return couldNotTell
        }
    }

    private static func startedBy(_ starter: ProcessStarter) -> String {
        switch starter {
        case .launchd: return "launchd"
        case .process(let name): return name
        case .unknown: return couldNotTell
        }
    }

    private static func ports(_ ports: [Int]?) -> String {
        guard let ports else { return notShown }
        return ports.isEmpty ? "none" : ports.sorted().map(String.init).joined(separator: ", ")
    }

    // MARK: Words

    private func tag(_ process: InventoryProcess, isKnown: Bool) -> (text: String, tone: ResourcePageContent.Tone)? {
        if leftovers.contains(process.name) { return ("Left behind", .warning) }
        if process.isSystem { return ("Part of macOS", .normal) }
        if isKnown { return nil }
        return ("Not recognised", Self.isLookalike(process) ? .warning : .normal)
    }

    private func unknownWords(_ process: InventoryProcess) -> (why: String, note: String) {
        if Self.isLookalike(process) {
            let same = "Its name is the same as a part of macOS, but this one is not part of macOS."
            return (Self.unknown, "\(same) \(Self.belongsSentence(process)).")
        }
        if leftovers.contains(process.name), case .app(let name, false) = process.owner {
            return (
                "A part of \(name) that kept running after you closed the app.",
                "My last checkup found it busy in every check. That drains the battery and warms the Mac."
            )
        }
        if process.isSystem && Self.isHidden(process) {
            return (
                "Part of macOS, and a part that apps like me are not allowed to look into.",
                "I can see that it exists. I cannot see its use or when it started."
            )
        }
        return (Self.unknown, factsSentence(process))
    }

    /// "It belongs to no app, and it has been running for 12 days. That is all I can say."
    private func factsSentence(_ process: InventoryProcess) -> String {
        let belongs = Self.belongsSentence(process)
        guard let startedAt = process.startedAt else { return "\(belongs). That is all I can say." }
        let running = Format.days(seconds: max(0, source.now.timeIntervalSince(startedAt)))
        return "\(belongs), and it has been running for \(running). That is all I can say."
    }

    private static func belongsSentence(_ process: InventoryProcess) -> String {
        if process.isSystem { return "It is part of macOS" }
        switch process.owner {
        case .app(let name, let isRunning):
            return isRunning ? "It belongs to \(name)" : "It belongs to \(name), which is closed"
        case .none: return "It belongs to no app"
        case .unknown: return "I could not tell what it belongs to"
        }
    }

    /// A name from the table's macOS entries on a process that is not part of macOS.
    private static func isLookalike(_ process: InventoryProcess) -> Bool {
        !process.isSystem && KnownProcesses.isMacOSName(process.name)
    }

    private static func isHidden(_ process: InventoryProcess) -> Bool {
        process.startedAt == nil && process.processorPercent == nil && process.memoryBytes == nil
    }

    // MARK: History

    /// Memory from the saved checkups that hold this same process, by name and start time to the second,
    /// oldest first and scaled 0 to 100 of the largest. Nil with fewer points than the limit asks for.
    private func memoryLine(_ process: InventoryProcess) -> ResourcePageContent.Series? {
        guard let startedAt = process.startedAt else { return nil }
        let second = Int(startedAt.timeIntervalSince1970)
        let bytes = history.sorted { $0.takenAt < $1.takenAt }.compactMap { point in
            point.processes.first { saved in
                saved.name == process.name && Int(saved.startedAt.timeIntervalSince1970) == second
                    && saved.bytes != nil
            }?.bytes
        }
        guard bytes.count >= historyLimits.minimumPoints, let largest = bytes.max() else { return nil }
        let values = bytes.map { largest > 0 ? Double($0) / Double(largest) * 100 : 0 }
        return ResourcePageContent.Series(caption: "Memory, from my notes", values: values)
    }
}
