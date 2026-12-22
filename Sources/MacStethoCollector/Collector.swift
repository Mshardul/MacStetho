import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoSettings

/// Tells the user about a problem. The app turns it into words and a notification.
public protocol AlertDelivering: Sendable {
    /// Shows one alert.
    func deliver(_ problem: Problem) async
}

/// The words and picture of one alert, made by the screens and shown by the system.
public struct AlertMessage: Equatable, Sendable {
    /// The problem's id. It is all a notification carries.
    public let id: String
    /// The title.
    public let title: String
    /// The text under it.
    public let text: String
    /// The doctor's mood for the picture.
    public let moodName: String

    /// A message.
    public init(id: String, title: String, text: String, moodName: String) {
        self.id = id
        self.title = title
        self.text = text
        self.moodName = moodName
    }
}

/// Takes light readings in the background, reads the process list only when it has a reason, judges what it
/// sees, saves points to the history and tells the user about serious problems that last.
///
/// It is driven from outside by `tick`, so it can be tested with a made-up clock. It does nothing between ticks.
public actor Collector {
    private static let largestBuffer = 500
    private static let flushEvery: TimeInterval = 3_600

    private let sampler: any LightSampling
    private let processes: any ProcessSampling
    private let store: any HistoryStoring
    private let deliverer: any AlertDelivering
    private let ownCost: any OwnCostReader
    private let muted: @Sendable () -> [String: Date]
    private let enabled: @Sendable () -> Set<Problem.Kind>
    private let startup: any StartupReading
    private let seen: any StartupSeenStoring
    private let sleep: any SleepHoldingReading
    private var network: NetworkCollector
    private var sleepJudge = SleepHoldJudge()
    private var judge: ProblemJudge
    private var ledger = AlertLedger()
    private var governor = Governor()
    private var settings: AppSettings
    private var state = CollectorState()
    private var lastRead: Date?
    private var lastStartupRead: Date?
    private var newStartupAlerted = false
    private var lastPoint: Date?
    private var lastFlush: Date?
    private var buffer: [HistoryPoint] = []

    /// A collector. Everything it touches is given to it, so a test can give made-up parts.
    public init(
        sampler: any LightSampling, processes: any ProcessSampling, store: any HistoryStoring,
        deliverer: any AlertDelivering, ownCost: any OwnCostReader, judge: ProblemJudge, settings: AppSettings,
        muted: @escaping @Sendable () -> [String: Date], enabled: @escaping @Sendable () -> Set<Problem.Kind>,
        startup: any StartupReading = NoStartupList(), seen: any StartupSeenStoring = InMemoryStartupSeenStore(),
        sleep: any SleepHoldingReading = NoSleepHolding(), network: NetworkCollectorParts? = nil
    ) {
        self.sampler = sampler
        self.processes = processes
        self.store = store
        self.deliverer = deliverer
        self.ownCost = ownCost
        self.judge = judge
        self.settings = settings
        self.muted = muted
        self.enabled = enabled
        self.startup = startup
        self.seen = seen
        self.sleep = sleep
        let interval = Duration.seconds(settings.background.processReadMinutes * 60)
        self.network = NetworkCollector(parts: network ?? .none(processReadInterval: interval))
    }

    /// Records that the Mac went to sleep or the display turned off. Sleep does not mark the day incomplete.
    public func noteAsleep(at now: Date) {
        network.notePause(at: now)
    }

    /// Records that the Mac woke. The next light sample has counters and no rate.
    public func noteAwake(at now: Date) {
        network.noteWake(at: now)
    }

    /// Uses new settings from the next tick.
    public func updateSettings(_ new: AppSettings) {
        settings = new
    }

    /// One step: sample, maybe read processes, judge, alert, maybe save a point. Nothing happens while asleep.
    public func tick(at now: Date, context: CollectorContext) async -> CollectorState {
        guard !context.asleep else {
            network.notePause(at: now)
            state.nextInterval = nil
            return state
        }
        network.noteWake(at: now)
        network.noteSilentGap(until: now, longerThan: silentGapLimit(settings: settings, lastWait: state.nextInterval))
        network.noteRecording(context.recording, at: now)
        governor.note(ownCost.read(), at: now)
        let governed = governor.isOverBudget
        let light = await sampledLight(at: now)
        guard context.recording else {
            return await idleTick(light, context: context, governed: governed, now: now)
        }
        return await recordingTick(light, context: context, governed: governed, now: now)
    }

    /// Light sample with live rates, and the whole-Mac ledger updated from the counters.
    private func sampledLight(at now: Date) async -> LightSample {
        let light = network.withRates(await sampler.sample().at(now))
        network.noteInterface(light)
        network.previous = light
        return light
    }

    /// Judging, `nettop` on the process-read cadence, history and alerts.
    private func recordingTick(
        _ light: LightSample, context: CollectorContext, governed: Bool, now: Date
    ) async -> CollectorState {
        judge.note(light)
        let pointDue =
            lastPoint.map { now.timeIntervalSince($0) >= Double(settings.background.historyMinutes * 60) } ?? true
        let read = (governed ? false : shouldRead(light, context: context, now: now)) || (pointDue && !governed)
        let samples = read ? await readProcesses(at: now) : nil
        if let samples { judge.note(samples) }
        if read {
            var work = network
            await work.readApps(at: now, light: light)
            network = work
        }
        let sleepFindings = await noteSleep(at: now, context: context, governed: governed, sampled: read)
        if pointDue { addPoint(light, samples, at: now) }
        if buffer.count >= Self.largestBuffer || flushIsDue(now) { await flushHistory(at: now) }
        newStartupAlerted = false
        if !governed { await checkStartup(at: now) }
        await alert(at: now)
        _ = finish(light, context: context, governed: governed, now: now)
        state.sleepFindings = sleepFindings
        state.leftoverFindings = network.leftoverFindings
        return state
    }

    private func idleTick(
        _ light: LightSample, context: CollectorContext, governed: Bool, now: Date
    ) async -> CollectorState {
        let findings = await noteSleep(at: now, context: context, governed: governed)
        state = CollectorState(
            lastLight: light,
            nextInterval: Cadence.interval(for: context, tracking: false, limits: settings.background),
            ownMemoryBytes: governor.residentBytes, ownProcessorPercentLastHour: governor.lastHourPercent,
            sleepFindings: findings, leftoverFindings: network.leftoverFindings)
        return state
    }

    /// Reads sleep holders on the process-read beat, or whenever the window or panel is open and monitoring is off.
    private func noteSleep(
        at now: Date, context: CollectorContext, governed: Bool, sampled: Bool = false
    ) async -> [Finding] {
        let open = context.panelOpen || context.windowOnProcessPage
        guard !governed, context.recording || open else { return state.sleepFindings }
        if context.recording, !sampled, !open { return state.sleepFindings }
        guard let holders = try? await sleep.holders() else { return state.sleepFindings }
        return sleepJudge.note(holders, at: now, minutes: settings.battery.sleepHoldMinutes)
    }

    /// Writes the buffered points in one rewrite. A store that is not available keeps them for the next try.
    public func flushHistory(at now: Date) async {
        lastFlush = now
        network.saveLedger()
        guard !buffer.isEmpty else { return }
        if (try? await store.append(buffer, limits: settings.history)) != nil { buffer = [] }
    }

    private func shouldRead(_ light: LightSample, context: CollectorContext, now: Date) -> Bool {
        guard let last = lastRead else { return true }
        let since = now.timeIntervalSince(last)
        let background = settings.background
        if since >= Double(background.processReadMinutes * 60) { return true }
        let busy = (light.wholeMacPercent ?? 0) >= settings.processor.highPercent
        if busy && since >= Double(background.normalSeconds) { return true }
        return context.windowOnProcessPage && since >= Double(background.normalSeconds)
    }

    private func readProcesses(at now: Date) async -> ProcessSamples? {
        lastRead = now
        let limits = settings.processor
        guard
            let found = try? await processes.sample(
                count: limits.samples, spacing: .milliseconds(limits.spacingMilliseconds))
        else { return nil }
        return ProcessSamples(samples: found.samples, coreCount: found.coreCount, takenAt: now)
    }

    private func addPoint(_ light: LightSample, _ samples: ProcessSamples?, at now: Date) {
        lastPoint = now
        guard
            let point = BackgroundPoint.make(
                light: light, processes: samples, takenAt: now, processesPerPoint: settings.history.processesPerPoint,
                networkToday: network.wholeMacToday)
        else { return }
        buffer.append(point)
    }

    private func flushIsDue(_ now: Date) -> Bool {
        guard let last = lastFlush else {
            lastFlush = now
            return false
        }
        return now.timeIntervalSince(last) >= Self.flushEvery
    }

    private func alert(at now: Date) async {
        let due = ledger.toDeliver(
            problems: judge.problems(at: now), now: now, mutedUntil: muted(), enabled: enabled())
        for problem in due { await deliverer.deliver(problem) }
    }

    private func finish(
        _ light: LightSample, context: CollectorContext, governed: Bool, now: Date
    ) -> CollectorState {
        let background = settings.background
        var next = Cadence.interval(for: context, tracking: judge.tracksSomething, limits: background)
        if governed { next = .seconds(background.slowSeconds) }
        state = CollectorState(
            lastLight: light, problems: judge.problems(at: now), nextInterval: next, slowedByGovernor: governed,
            ownMemoryBytes: governor.residentBytes, ownProcessorPercentLastHour: governor.lastHourPercent,
            newStartupAlerted: newStartupAlerted)
        return state
    }
}

extension Collector {
    /// Reads the startup list on its own beat, records items seen switched on, and alerts for new ones.
    fileprivate func checkStartup(at now: Date) async {
        let gap = Double(settings.background.startupReadMinutes * 60)
        if let last = lastStartupRead, now.timeIntervalSince(last) < gap { return }
        lastStartupRead = now
        let loaded: StartupSeen?
        do {
            loaded = try await seen.load()
        } catch {
            return
        }
        let snapshot: StartupSnapshot
        do {
            snapshot = try await startup.items()
        } catch {
            return
        }
        let switchedOn = snapshot.items.filter(\.isOn)
        if loaded == nil {
            try? await seen.save(StartupSeen(baselineTaken: true, labelsOn: Set(switchedOn.map(\.id))))
            return
        }
        guard var current = loaded else { return }
        let due = switchedOn.filter { !current.labelsOn.contains($0.id) }.sorted { $0.id < $1.id }
        current.labelsOn.formUnion(due.map(\.id))
        current.baselineTaken = true
        do {
            try await seen.save(current)
        } catch {
            return
        }
        await deliverNewStartup(due, at: now)
    }

    private func deliverNewStartup(_ due: [StartupItem], at now: Date) async {
        guard enabled().contains(.newStartup) else { return }
        for item in due {
            let owner: String?
            if case .app(let name, _) = item.owner { owner = name } else { owner = nil }
            await deliverer.deliver(
                Problem(
                    id: Problem.newStartupPrefix + item.id, kind: .newStartup, subject: item.name, since: now,
                    ownerName: owner, startupSource: item.source))
            newStartupAlerted = true
        }
    }
}
