/// A setting that may be of the wrong kind without spoiling the rest of the file.
struct Entry<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) {
        value = try? Value(from: decoder)
    }
}

/// A block of limits in the file where any field may be missing or wrong on its own.
protocol LimitFields: Decodable {
    associatedtype Limits: CheckedLimits

    /// The limits with each missing or wrong field replaced by its default, and whether any field was wrong.
    /// If the result still makes no sense, the last working limits and `true`.
    func resolve(lastWorking: Limits) -> (limits: Limits, hadWrongField: Bool)
}

/// Limits that can say whether they make sense.
protocol CheckedLimits: Decodable {
    var isValid: Bool { get }
    static var standard: Self { get }
}

extension DiskSpaceLimits: CheckedLimits {
    static var standard: Self { .default }
}

extension ProcessorLimits: CheckedLimits {
    static var standard: Self { .default }
}

extension ProcessesLimits: CheckedLimits {
    static var standard: Self { .default }
}

extension MemoryLimits: CheckedLimits {
    static var standard: Self { .default }
}

extension BatteryLimits: CheckedLimits {
    static var standard: Self { .default }
}

extension NetworkLimits: CheckedLimits {
    static var standard: Self { .default }
}

extension HistoryLimits: CheckedLimits {
    static var standard: Self { .default }
}

extension BackgroundLimits: CheckedLimits {
    static var standard: Self { .default }
}

/// Reads fields one at a time, noting when one is present but unusable.
private struct FieldReader {
    private(set) var hadWrongField = false

    mutating func read<Value>(_ entry: Entry<Value>?, _ fallback: Value, isValid: (Value) -> Bool) -> Value {
        guard let entry else { return fallback }
        if let value = entry.value, isValid(value) { return value }
        hadWrongField = true
        return fallback
    }

    mutating func reject() {
        hadWrongField = true
    }
}

private func finish<Limits: CheckedLimits>(
    _ limits: Limits, _ reader: FieldReader, lastWorking: Limits
) -> (limits: Limits, hadWrongField: Bool) {
    guard limits.isValid else { return (lastWorking.isValid ? lastWorking : .standard, true) }
    return (limits, reader.hadWrongField)
}

/// The processor block as written in the file.
struct ProcessorFields: LimitFields {
    let highPercent: Entry<Double>?
    let samples: Entry<Int>?
    let spacingMilliseconds: Entry<Int>?
    let leftoverFloorPercent: Entry<Double>?

    func resolve(lastWorking: ProcessorLimits) -> (limits: ProcessorLimits, hadWrongField: Bool) {
        let standard = ProcessorLimits.default
        var reader = FieldReader()
        let high = reader.read(highPercent, standard.highPercent) { (1...100).contains($0) }
        let count = reader.read(samples, standard.samples) { (3...20).contains($0) }
        let spacing = reader.read(spacingMilliseconds, standard.spacingMilliseconds) { (100...10_000).contains($0) }
        var floor = reader.read(leftoverFloorPercent, standard.leftoverFloorPercent) { $0 >= 1 }
        if floor > high {
            floor = standard.leftoverFloorPercent
            reader.reject()
        }
        let limits = ProcessorLimits(
            highPercent: high, samples: count, spacingMilliseconds: spacing, leftoverFloorPercent: floor)
        return finish(limits, reader, lastWorking: lastWorking)
    }
}

/// The processes block as written in the file.
struct ProcessesFields: LimitFields {
    let maxRows: Entry<Int>?
    let gapMilliseconds: Entry<Int>?

    func resolve(lastWorking: ProcessesLimits) -> (limits: ProcessesLimits, hadWrongField: Bool) {
        let standard = ProcessesLimits.default
        var reader = FieldReader()
        let limits = ProcessesLimits(
            maxRows: reader.read(maxRows, standard.maxRows) { (50...5_000).contains($0) },
            gapMilliseconds: reader.read(gapMilliseconds, standard.gapMilliseconds) { (200...5_000).contains($0) })
        return finish(limits, reader, lastWorking: lastWorking)
    }
}

/// The history block as written in the file.
struct HistoryFields: LimitFields {
    let keepDays: Entry<Int>?
    let sizeCapMegabytes: Entry<Int>?
    let processesPerPoint: Entry<Int>?
    let minimumPoints: Entry<Int>?
    let minimumTrendDays: Entry<Int>?
    let lookBackDays: Entry<Int>?

    func resolve(lastWorking: HistoryLimits) -> (limits: HistoryLimits, hadWrongField: Bool) {
        let standard = HistoryLimits.default
        var reader = FieldReader()
        let trendDays = reader.read(minimumTrendDays, standard.minimumTrendDays) { (1...30).contains($0) }
        var lookBack = reader.read(lookBackDays, standard.lookBackDays) { (2...90).contains($0) }
        if lookBack < trendDays {
            lookBack = max(standard.lookBackDays, trendDays)
            reader.reject()
        }
        let limits = HistoryLimits(
            keepDays: reader.read(keepDays, standard.keepDays) { (1...365).contains($0) },
            sizeCapMegabytes: reader.read(sizeCapMegabytes, standard.sizeCapMegabytes) { (1...500).contains($0) },
            processesPerPoint: reader.read(processesPerPoint, standard.processesPerPoint) { (1...20).contains($0) },
            minimumPoints: reader.read(minimumPoints, standard.minimumPoints) { (2...50).contains($0) },
            minimumTrendDays: trendDays,
            lookBackDays: lookBack)
        return finish(limits, reader, lastWorking: lastWorking)
    }
}

/// The background block as written in the file.
struct BackgroundFields: LimitFields {
    let fastSeconds: Entry<Int>?
    let normalSeconds: Entry<Int>?
    let slowSeconds: Entry<Int>?
    let processReadMinutes: Entry<Int>?
    let historyMinutes: Entry<Int>?
    let diskLastsMinutes: Entry<Int>?
    let stuckLastsMinutes: Entry<Int>?
    let startupReadMinutes: Entry<Int>?

    func resolve(lastWorking: BackgroundLimits) -> (limits: BackgroundLimits, hadWrongField: Bool) {
        let standard = BackgroundLimits.default
        var reader = FieldReader()
        var fast = reader.read(fastSeconds, standard.fastSeconds) { (5...60).contains($0) }
        var normal = reader.read(normalSeconds, standard.normalSeconds) { (30...300).contains($0) }
        var slow = reader.read(slowSeconds, standard.slowSeconds) { (120...1800).contains($0) }
        if fast > normal || normal > slow {
            (fast, normal, slow) = (standard.fastSeconds, standard.normalSeconds, standard.slowSeconds)
            reader.reject()
        }
        let limits = BackgroundLimits(
            fastSeconds: fast, normalSeconds: normal, slowSeconds: slow,
            processReadMinutes: reader.read(processReadMinutes, standard.processReadMinutes) { (1...30).contains($0) },
            historyMinutes: reader.read(historyMinutes, standard.historyMinutes) { (5...120).contains($0) },
            diskLastsMinutes: reader.read(diskLastsMinutes, standard.diskLastsMinutes) { (1...60).contains($0) },
            stuckLastsMinutes: reader.read(stuckLastsMinutes, standard.stuckLastsMinutes) { (5...120).contains($0) },
            startupReadMinutes: reader.read(startupReadMinutes, standard.startupReadMinutes) {
                (5...120).contains($0)
            })
        return finish(limits, reader, lastWorking: lastWorking)
    }
}

/// The battery block as written in the file.
struct BatteryFields: LimitFields {
    let capacityAttentionPercent: Entry<Int>?
    let sleepHoldMinutes: Entry<Int>?
    let bluetoothChargeSoonPercent: Entry<Int>?
    let energySamples: Entry<Int>?
    let energySpacingMilliseconds: Entry<Int>?

    func resolve(lastWorking: BatteryLimits) -> (limits: BatteryLimits, hadWrongField: Bool) {
        let standard = BatteryLimits.default
        var reader = FieldReader()
        let limits = BatteryLimits(
            capacityAttentionPercent: reader.read(capacityAttentionPercent, standard.capacityAttentionPercent) {
                (50...95).contains($0)
            },
            sleepHoldMinutes: reader.read(sleepHoldMinutes, standard.sleepHoldMinutes) { (5...240).contains($0) },
            bluetoothChargeSoonPercent: reader.read(
                bluetoothChargeSoonPercent, standard.bluetoothChargeSoonPercent
            ) { (5...50).contains($0) },
            energySamples: reader.read(energySamples, standard.energySamples) { (2...5).contains($0) },
            energySpacingMilliseconds: reader.read(
                energySpacingMilliseconds, standard.energySpacingMilliseconds
            ) { (1000...2000).contains($0) })
        return finish(limits, reader, lastWorking: lastWorking)
    }
}

/// The network block as written in the file.
struct NetworkFields: LimitFields {
    let leftoverFloorMegabytes: Entry<Int>?
    let rateSamples: Entry<Int>?
    let rateSpacingMilliseconds: Entry<Int>?
    let nettopTimeoutSeconds: Entry<Int>?

    func resolve(lastWorking: NetworkLimits) -> (limits: NetworkLimits, hadWrongField: Bool) {
        let standard = NetworkLimits.default
        var reader = FieldReader()
        let limits = NetworkLimits(
            leftoverFloorMegabytes: reader.read(leftoverFloorMegabytes, standard.leftoverFloorMegabytes) {
                (1...10_000).contains($0)
            },
            rateSamples: reader.read(rateSamples, standard.rateSamples) { (2...5).contains($0) },
            rateSpacingMilliseconds: reader.read(rateSpacingMilliseconds, standard.rateSpacingMilliseconds) {
                (1000...2000).contains($0)
            },
            nettopTimeoutSeconds: reader.read(nettopTimeoutSeconds, standard.nettopTimeoutSeconds) {
                (3...20).contains($0)
            })
        return finish(limits, reader, lastWorking: lastWorking)
    }
}

/// The memory block as written in the file.
struct MemoryFields: LimitFields {
    let swapNeedsAttentionGigabytes: Entry<Double>?
    let swapSeriousGigabytes: Entry<Double>?
    let serverDays: Entry<Double>?
    let serverMemoryMegabytes: Entry<Double>?
    let runtimes: Entry<[String]>?

    func resolve(lastWorking: MemoryLimits) -> (limits: MemoryLimits, hadWrongField: Bool) {
        let standard = MemoryLimits.default
        var reader = FieldReader()
        let attention = reader.read(swapNeedsAttentionGigabytes, standard.swapNeedsAttentionGigabytes) { $0 > 0 }
        var serious = reader.read(swapSeriousGigabytes, standard.swapSeriousGigabytes) { $0 > 0 }
        if serious <= attention {
            serious = standard.swapSeriousGigabytes
            reader.reject()
        }
        let limits = MemoryLimits(
            swapNeedsAttentionGigabytes: attention,
            swapSeriousGigabytes: serious,
            serverDays: reader.read(serverDays, standard.serverDays) { $0 > 0 },
            serverMemoryMegabytes: reader.read(serverMemoryMegabytes, standard.serverMemoryMegabytes) { $0 > 0 },
            runtimes: reader.read(runtimes, standard.runtimes) { !$0.isEmpty })
        return finish(limits, reader, lastWorking: lastWorking)
    }
}
