import Foundation
import MacStethoCore

/// How the Processes lists are ordered and summed. A figure that could not be read sorts last and is never 0.
extension ProcessesSource {
    /// The processes sorted as asked: name A to Z, processor and memory biggest first, running since oldest first.
    static func sorted(_ processes: [InventoryProcess], by sort: ProcessesSort) -> [InventoryProcess] {
        processes.sorted { left, right in
            let order: Bool?
            switch sort {
            case .name: order = nil
            case .processor: order = descending(left.processorPercent, right.processorPercent)
            case .memory: order = descending(left.memoryBytes.map(Double.init), right.memoryBytes.map(Double.init))
            case .since:
                order = descending(
                    left.startedAt.map { -$0.timeIntervalSince1970 }, right.startedAt.map { -$0.timeIntervalSince1970 })
            }
            return order ?? byName(left, right)
        }
    }

    /// Whether `left` comes first by name, ignoring case, then by key so the order never changes between readings.
    static func byName(_ left: InventoryProcess, _ right: InventoryProcess) -> Bool {
        let order = left.name.caseInsensitiveCompare(right.name)
        return order == .orderedSame ? left.key < right.key : order == .orderedAscending
    }

    /// Whether the bigger value comes first, with `nil` last. `nil` when the two cannot be told apart.
    static func descending(_ left: Double?, _ right: Double?) -> Bool? {
        switch (left, right) {
        case (nil, nil): return nil
        case (nil, _): return false
        case (_, nil): return true
        case (let left?, let right?): return left == right ? nil : left > right
        }
    }

    /// The figure a group is sorted by: the sum of what was read, or `nil` when nothing was.
    static func total(_ members: [InventoryProcess], _ sort: ProcessesSort) -> Double? {
        let values =
            sort == .processor
            ? members.compactMap(\.processorPercent) : members.compactMap { $0.memoryBytes.map(Double.init) }
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    /// The sum of what was read, as "at least" when a member could not be read, or "not shown" when none was.
    static func sum(_ values: [Double?], _ format: (Double) -> String) -> String {
        let read = values.compactMap { $0 }
        guard !read.isEmpty else { return notShown }
        let total = format(read.reduce(0, +))
        return read.count < values.count ? "at least \(total)" : total
    }
}
