import MacStethoCore

/// How many confirmations a cleanup needs.
public enum Confirmation: Equatable, Sendable {
    /// One confirmation.
    case one
    /// A second confirmation, because a risky item is chosen.
    case second
}

/// What a cleanup will do, shown before it does it.
public struct TreatmentPlan: Equatable, Sendable {
    /// The items to remove.
    public let items: [CleanupItem]
    /// All the space they hold.
    public let totalBytes: Int64
    /// How many confirmations are needed.
    public let confirmation: Confirmation
    /// The part that goes to the Trash and so frees nothing until it is emptied.
    public let toTrashBytes: Int64
}

/// The bulk choice.
public enum Selecting {
    /// Only the safe items. Careful and risky items are never part of a bulk choice.
    public static func allSafe(from items: [CleanupItem]) -> [CleanupItem] {
        items.filter { $0.risk == .safe }
    }
}

/// The plan for the items the user chose. Items of an ignored finding are dropped, and an item that was not
/// named is never included, so a risky item enters only when it is named.
public func makePlan(choosing ids: Set<String>, from items: [CleanupItem], ignored: Set<String>) -> TreatmentPlan {
    let chosen = items.filter { ids.contains($0.id) && !ignored.contains($0.findingID) }
    return TreatmentPlan(
        items: chosen,
        totalBytes: chosen.reduce(0) { $0 + $1.bytes },
        confirmation: chosen.contains { $0.risk == .risky } ? .second : .one,
        toTrashBytes: chosen.filter { $0.method == .trash }.reduce(0) { $0 + $1.bytes })
}
