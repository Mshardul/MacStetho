import Foundation
import Synchronization

/// What the collector must know about the user's alert choices, kept where it can read it from any thread.
/// The window's model writes it whenever a choice changes.
public final class AlertRules: Sendable {
    private let values = Mutex<(muted: [String: Date], enabled: Set<Problem.Kind>)>(
        ([:], [.diskFull, .stuckApp, .newStartup]))

    /// Rules with every kind on and nothing muted.
    public init() {}

    /// Problems muted until a time, by id.
    public func muted() -> [String: Date] {
        values.withLock { $0.muted }
    }

    /// The kinds of alert the user wants.
    public func enabled() -> Set<Problem.Kind> {
        values.withLock { $0.enabled }
    }

    /// Replaces both.
    public func set(muted: [String: Date], enabled: Set<Problem.Kind>) {
        values.withLock { $0 = (muted, enabled) }
    }
}
