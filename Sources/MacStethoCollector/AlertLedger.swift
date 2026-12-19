import Foundation

/// Remembers which problems have already alerted, so each alerts once.
public struct AlertLedger: Sendable {
    private var alerted: Set<String> = []

    /// A ledger that has alerted nothing.
    public init() {}

    /// The problems to tell the user about now. A problem alerts once. It alerts again only after it has cleared
    /// and returned. A muted problem, or one whose kind is switched off, is skipped and not counted as told.
    public mutating func toDeliver(
        problems: [Problem], now: Date, mutedUntil: [String: Date], enabled: Set<Problem.Kind>
    ) -> [Problem] {
        alerted.formIntersection(problems.map(\.id))
        var delivered: [Problem] = []
        for problem in problems where !alerted.contains(problem.id) {
            guard enabled.contains(problem.kind) else { continue }
            if let until = mutedUntil[problem.id], until > now { continue }
            alerted.insert(problem.id)
            delivered.append(problem)
        }
        return delivered
    }
}
