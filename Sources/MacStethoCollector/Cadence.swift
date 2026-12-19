import MacStethoSettings

/// How long to wait before the next sample.
public enum Cadence {
    /// The wait for this context, or nil when nothing should be sampled (the Mac sleeps).
    /// Fast while the panel is open or a problem is being tracked. Slow on battery, in Low Power Mode or under
    /// thermal pressure. Normal otherwise. Fast wins over slow, so an open panel is never stale.
    public static func interval(for context: CollectorContext, tracking: Bool, limits: BackgroundLimits) -> Duration? {
        if context.asleep { return nil }
        if context.panelOpen || tracking { return .seconds(limits.fastSeconds) }
        if context.onBattery || context.lowPowerMode || context.thermalPressure { return .seconds(limits.slowSeconds) }
        return .seconds(limits.normalSeconds)
    }
}
