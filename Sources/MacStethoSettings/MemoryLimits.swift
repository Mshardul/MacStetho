/// The limits of the memory check.
public struct MemoryLimits: Codable, Equatable, Sendable {
    /// Swap in use at or above this, in gigabytes, needs attention.
    public let swapNeedsAttentionGigabytes: Double
    /// Swap in use at or above this, in gigabytes, is serious.
    public let swapSeriousGigabytes: Double
    /// A dev server counts after running this many days.
    public let serverDays: Double
    /// A dev server counts when holding at least this many megabytes.
    public let serverMemoryMegabytes: Double
    /// Names of the programs that run dev servers.
    public let runtimes: [String]

    /// The limits, each in its own unit.
    public init(
        swapNeedsAttentionGigabytes: Double,
        swapSeriousGigabytes: Double,
        serverDays: Double,
        serverMemoryMegabytes: Double,
        runtimes: [String]
    ) {
        self.swapNeedsAttentionGigabytes = swapNeedsAttentionGigabytes
        self.swapSeriousGigabytes = swapSeriousGigabytes
        self.serverDays = serverDays
        self.serverMemoryMegabytes = serverMemoryMegabytes
        self.runtimes = runtimes
    }

    /// The limits used until the user changes them.
    public static let `default` = MemoryLimits(
        swapNeedsAttentionGigabytes: 2,
        swapSeriousGigabytes: 4,
        serverDays: 1,
        serverMemoryMegabytes: 200,
        runtimes: ["node", "python", "ruby", "php", "deno", "bun", "java"])

    /// Whether the swap limits rise from "needs attention" to "serious", the rest are positive and there is a runtime.
    public var isValid: Bool {
        swapNeedsAttentionGigabytes.isFinite && swapNeedsAttentionGigabytes > 0
            && swapSeriousGigabytes.isFinite && swapSeriousGigabytes > swapNeedsAttentionGigabytes
            && serverDays.isFinite && serverDays > 0
            && serverMemoryMegabytes.isFinite && serverMemoryMegabytes > 0
            && !runtimes.isEmpty
    }
}
