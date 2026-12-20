import Foundation
import MacStethoCore

/// One reading of the process list, and where the user is on the page, ready to be put in words.
struct ProcessesSource {
    typealias Group = ProcessesPageContent.Group
    typealias Row = ProcessesPageContent.Row
    typealias PortRow = ProcessesPageContent.PortRow

    static let notShown = "not shown"
    private static let macOSGroup = "macOS"
    private static let noAppGroup = "none"
    private static let unknownGroup = "unknown"
    private static let appPrefix = "app:"

    /// The processes listed, at most the limit.
    let processes: [InventoryProcess]
    /// How many processes were found before the limit.
    let totalFound: Int
    /// When the reading ended.
    let takenAt: Date
    let navigation: ProcessesNavigation
    let now: Date
    let timeZone: TimeZone

    init(
        snapshot: ProcessInventorySnapshot, maxRows: Int, navigation: ProcessesNavigation, now: Date,
        timeZone: TimeZone
    ) {
        processes = Array(snapshot.processes.prefix(max(maxRows, 0)))
        totalFound = max(snapshot.totalFound, processes.count)
        takenAt = snapshot.takenAt
        self.navigation = navigation
        self.now = now
        self.timeZone = timeZone
    }

    /// The search, without spaces around it. Empty when nothing is searched.
    var query: String {
        navigation.view == .all ? navigation.query.trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }

    /// The processes the search matches, by name or owning app, ignoring case. All of them when nothing is searched.
    var matching: [InventoryProcess] {
        let query = query
        guard !query.isEmpty else { return processes }
        return processes.filter { process in
            if process.name.range(of: query, options: .caseInsensitive) != nil { return true }
            guard case .app(let name, _) = process.owner else { return false }
            return name.range(of: query, options: .caseInsensitive) != nil
        }
    }

    /// The processes that listen on at least one port.
    var listening: [InventoryProcess] {
        processes.filter { !($0.listeningPorts ?? []).isEmpty }
    }

    // MARK: All

    /// One row per process the search matches, sorted as asked, figures not read last.
    var rows: [Row] {
        Self.sorted(matching, by: navigation.sort).map { row($0, note: ownerNote($0)) }
    }

    // MARK: Ports

    /// One row per listening port, by port number.
    var ports: [PortRow] {
        let pairs = processes.flatMap { process in (process.listeningPorts ?? []).map { (port: $0, process: process) } }
        return
            pairs
            .sorted { $0.port != $1.port ? $0.port < $1.port : Self.byName($0.process, $1.process) }
            .map { pair in
                PortRow(
                    id: "\(pair.process.key):\(pair.port)", processKey: pair.process.key, port: pair.port,
                    name: pair.process.name,
                    note: ownerNote(pair.process), since: since(pair.process.startedAt))
            }
    }

    // MARK: By app

    /// The apps by memory (or processor when sorted so), then macOS, then no app, then owner not known.
    var groups: [Group] {
        let members = Dictionary(grouping: processes, by: Self.groupID)
        let sort = groupSort
        let apps = members.keys.filter { $0.hasPrefix(Self.appPrefix) }.sorted { left, right in
            let order = Self.descending(
                Self.total(members[left] ?? [], sort), Self.total(members[right] ?? [], sort))
            return order ?? (left < right)
        }
        let fixed = [Self.macOSGroup, Self.noAppGroup, Self.unknownGroup].filter { members[$0] != nil }
        return (apps + fixed).map { group(id: $0, members: members[$0] ?? []) }
    }

    /// By app sorts by processor when asked, otherwise by memory, biggest first.
    private var groupSort: ProcessesSort {
        navigation.sort == .processor ? .processor : .memory
    }

    private func group(id: String, members: [InventoryProcess]) -> Group {
        let children = Self.sorted(members, by: groupSort).map { row($0, note: starterNote($0)) }
        return Group(
            id: id, name: Self.groupName(id), note: groupNote(id: id, members: members),
            processor: Self.sum(members.map(\.processorPercent), Format.percent),
            memory: Self.sum(members.map { $0.memoryBytes.map(Double.init) }, Format.memoryAmount),
            isOpen: navigation.openGroups.contains(id), children: children)
    }

    private func groupNote(id: String, members: [InventoryProcess]) -> String {
        let count = members.count
        guard id.hasPrefix(Self.appPrefix) else {
            let processes = "\(Format.count(count)) process\(count == 1 ? "" : "es")"
            return id == Self.macOSGroup ? "\(processes), part of macOS" : processes
        }
        let helpers = "\(Format.count(count)) helper\(count == 1 ? "" : "s")"
        let closed = members.allSatisfy { if case .app(_, false) = $0.owner { true } else { false } }
        return closed ? "\(helpers), closed" : helpers
    }

    private static func groupID(_ process: InventoryProcess) -> String {
        if process.isSystem { return macOSGroup }
        switch process.owner {
        case .app(let name, _): return appPrefix + name
        case .none: return noAppGroup
        case .unknown: return unknownGroup
        }
    }

    private static func groupName(_ id: String) -> String {
        switch id {
        case macOSGroup: return "macOS"
        case noAppGroup: return "Not part of an app"
        case unknownGroup: return "Owner not known"
        default: return String(id.dropFirst(appPrefix.count))
        }
    }

    // MARK: Rows

    private func row(_ process: InventoryProcess, note: String) -> Row {
        Row(
            id: process.key, name: process.name, note: note,
            processor: process.processorPercent.map(Format.percent) ?? Self.notShown,
            memory: process.memoryBytes.map { Format.memoryAmount(Double($0)) } ?? Self.notShown,
            since: since(process.startedAt))
    }

    /// What it belongs to, as "Google Chrome", "part of macOS" or "no app".
    private func ownerNote(_ process: InventoryProcess) -> String {
        if process.isSystem { return "part of macOS" }
        switch process.owner {
        case .app(let name, let isRunning): return isRunning ? name : "\(name), closed"
        case .none: return "no app"
        case .unknown: return "owner not known"
        }
    }

    /// Who started it, as "started by launchd". Empty when that could not be told.
    private func starterNote(_ process: InventoryProcess) -> String {
        switch process.starter {
        case .launchd: return "started by launchd"
        case .process(let name): return "started by \(name)"
        case .unknown: return ""
        }
    }

    /// When it started, as "Today 08:40", "Yesterday 22:14" or "3 days ago".
    func since(_ date: Date?) -> String {
        guard let date else { return Self.notShown }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let days =
            calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now))
            .day ?? 0
        let time = Format.date(date, "HH:mm", in: timeZone)
        if days <= 0 { return "Today \(time)" }
        return days == 1 ? "Yesterday \(time)" : "\(days) days ago"
    }
}
