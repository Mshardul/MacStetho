import Foundation

/// How full a battery is compared with when it was new, from milliamp-hours.
public enum BatteryCapacity {
    /// `min(100, round(full / design * 100))`. Nil when either number is missing or not a capacity.
    public static func percent(design: Int?, full: Int?) -> Double? {
        guard let design, let full, design > 0, full > 100 else { return nil }
        return min(100, (Double(full) / Double(design) * 100).rounded())
    }
}

/// Where the Mac is taking power from.
public enum BatteryPower: Equatable, Sendable {
    case battery, adapter
}

/// The health estimate macOS publishes, when it does.
public enum BatteryHealthLevel: Equatable, Sendable {
    case good, fair, poor
}

/// The battery condition macOS publishes, when it does.
public enum BatteryCondition: Equatable, Sendable {
    case good, checkBattery, permanentFailure
}

/// What the built-in battery is doing now. A missing figure is nil, never 0.
public struct BatteryHealth: Equatable, Sendable {
    /// Whether this Mac has a built-in battery.
    public let hasBattery: Bool
    /// Charge now, in percent.
    public let chargePercent: Double?
    /// Battery or adapter.
    public let power: BatteryPower?
    /// Whether it is charging.
    public let isCharging: Bool?
    /// Capacity compared with when new, in percent.
    public let capacityPercent: Double?
    /// Charge cycles so far.
    public let cycleCount: Int?
    /// macOS health, if published.
    public let health: BatteryHealthLevel?
    /// macOS condition, if published.
    public let condition: BatteryCondition?

    /// A health reading.
    public init(
        hasBattery: Bool, chargePercent: Double? = nil, power: BatteryPower? = nil, isCharging: Bool? = nil,
        capacityPercent: Double? = nil, cycleCount: Int? = nil, health: BatteryHealthLevel? = nil,
        condition: BatteryCondition? = nil
    ) {
        self.hasBattery = hasBattery
        self.chargePercent = chargePercent
        self.power = power
        self.isCharging = isCharging
        self.capacityPercent = capacityPercent
        self.cycleCount = cycleCount
        self.health = health
        self.condition = condition
    }

    /// A Mac with no built-in battery.
    public static let none = BatteryHealth(hasBattery: false)
}

/// The charge limit and other holders of the charge, as the charging file tells them.
public struct ChargeLimit: Equatable, Sendable {
    /// The numeric limit, if one is set.
    public let limitPercent: Int?
    /// Optimized Battery Charging is holding the charge.
    public let optimizedHolding: Bool
    /// Another app's limiter is active.
    public let otherAppLimiter: Bool
    /// Whether the charging file could be read.
    public let readable: Bool

    /// A charge-limit reading.
    public init(limitPercent: Int?, optimizedHolding: Bool, otherAppLimiter: Bool, readable: Bool) {
        self.limitPercent = limitPercent
        self.optimizedHolding = optimizedHolding
        self.otherAppLimiter = otherAppLimiter
        self.readable = readable
    }

    /// The file could not be read.
    public static let unread = ChargeLimit(
        limitPercent: nil, optimizedHolding: false, otherAppLimiter: false, readable: false)
}

/// Facts the battery check judges.
public struct BatteryFacts: Equatable, Sendable {
    /// Health of the built-in battery, or that there is none.
    public let health: BatteryHealth
    /// Charge limit, which may be unread without failing health.
    public let limit: ChargeLimit

    /// Facts from the two readers.
    public init(health: BatteryHealth, limit: ChargeLimit) {
        self.health = health
        self.limit = limit
    }
}

/// One process's processor energy at one sample.
public struct EnergyProcess: Equatable, Sendable {
    /// The process number, used only to match two samples. Never shown.
    public let id: Int32
    /// The executable's name.
    public let name: String
    /// The owning app, if known.
    public let ownerName: String?
    /// Cumulative processor energy in nanojoules, or nil if it could not be read.
    public let energyNanojoules: UInt64?

    /// One process.
    public init(id: Int32 = 0, name: String, ownerName: String?, energyNanojoules: UInt64?) {
        self.id = id
        self.name = name
        self.ownerName = ownerName
        self.energyNanojoules = energyNanojoules
    }
}

/// One energy sample.
public struct EnergySample: Equatable, Sendable {
    /// The processes read.
    public let processes: [EnergyProcess]
    /// When it was taken.
    public let takenAt: Date

    /// A sample.
    public init(processes: [EnergyProcess], takenAt: Date) {
        self.processes = processes
        self.takenAt = takenAt
    }
}

/// An app that is keeping the Mac or the screen from idle sleep.
public struct SleepHolder: Equatable, Sendable {
    /// The executable's name.
    public let name: String
    /// The owning app, if known.
    public let ownerName: String?
    /// It prevents idle system sleep.
    public let holdsSystemSleep: Bool
    /// It prevents idle display sleep.
    public let holdsDisplaySleep: Bool

    /// One holder.
    public init(name: String, ownerName: String?, holdsSystemSleep: Bool, holdsDisplaySleep: Bool) {
        self.name = name
        self.ownerName = ownerName
        self.holdsSystemSleep = holdsSystemSleep
        self.holdsDisplaySleep = holdsDisplaySleep
    }

    /// The name shown: the owning app, else the executable.
    public var shownName: String { ownerName ?? name }
}

/// A Bluetooth device that may report a battery.
public struct BluetoothDevice: Equatable, Sendable {
    /// The display name.
    public let name: String
    /// Charge percent, or nil when the device does not say.
    public let percent: Int?

    /// One device.
    public init(name: String, percent: Int?) {
        self.name = name
        self.percent = percent
    }
}

/// Reads the built-in battery.
public protocol BatteryHealthReading: Sendable {
    /// Health now.
    func health() async throws -> BatteryHealth
}

/// Reads the charge limit.
public protocol ChargeLimitReading: Sendable {
    /// The limit now.
    func limit() async throws -> ChargeLimit
}

/// Reads processor energy per process.
public protocol EnergyRankingReading: Sendable {
    /// One sample.
    func sample() async throws -> EnergySample
}

/// Reads what is keeping the Mac awake.
public protocol SleepHoldingReading: Sendable {
    /// Holders now.
    func holders() async throws -> [SleepHolder]
}

/// Reads Bluetooth device batteries.
public protocol BluetoothBatteryReading: Sendable {
    /// Devices now.
    func devices() async throws -> [BluetoothDevice]
}

/// A health reader that cannot read, for tests and for a model given none.
public struct NoBatteryHealth: BatteryHealthReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func health() async throws -> BatteryHealth { throw ReadError.unavailable }
}

/// A charge-limit reader that cannot read.
public struct NoChargeLimit: ChargeLimitReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func limit() async throws -> ChargeLimit { throw ReadError.unavailable }
}

/// An energy reader that cannot read.
public struct NoEnergyRanking: EnergyRankingReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func sample() async throws -> EnergySample { throw ReadError.unavailable }
}

/// A sleep reader that cannot read.
public struct NoSleepHolding: SleepHoldingReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func holders() async throws -> [SleepHolder] { throw ReadError.unavailable }
}

/// A Bluetooth reader that cannot read.
public struct NoBluetoothBattery: BluetoothBatteryReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func devices() async throws -> [BluetoothDevice] { throw ReadError.unavailable }
}
