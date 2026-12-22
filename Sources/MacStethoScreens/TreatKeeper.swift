import Foundation
import MacStethoCore
import MacStethoTreatment
import Observation

/// Where the Prescription steps are. It holds item ids and sizes, never words.
enum TreatPhase: Equatable {
    case picking
    case confirming(TreatmentPlan)
    case treating(TreatmentPlan, done: Int, stopping: Bool)
    case finished(TreatmentPlan, TreatmentResult)
    case refused(Refusal, TreatmentPlan)
}

/// Holds the findings picked on the Prescription page and runs one treatment at a time through the `Treater`.
/// Nothing is removed until the user agrees, and never while the ignore list cannot be read.
@MainActor @Observable
final class TreatKeeper {
    /// The finding ids picked.
    private(set) var picked: Set<String> = []
    /// Where the steps are.
    private(set) var phase = TreatPhase.picking
    /// Whether the second question for a Risky item was answered yes.
    private(set) var secondConfirmed = false
    /// Whether the "What happened" dialog is open.
    private(set) var showingDetails = false
    /// Whether the findings listed are from before the last treatment, so nothing in them can be picked.
    private(set) var stale = false

    /// The findings the shown dialog was made from, or nil when it was made from what a retry left.
    @ObservationIgnored private var scope: Set<String>?
    /// Whether the checkup now running started after the last treatment ended.
    @ObservationIgnored private var startedSinceEnd = false
    /// Whether such a checkup has been shown since the last treatment ended.
    @ObservationIgnored private var shownSinceEnd = false
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var stopTask: Task<Void, Never>?
    private let treater: Treater
    private let ignored: IgnoreList

    /// A keeper that runs through `treater`. Without one, it records in `activity` and removes nothing.
    init(treater: Treater?, activity: any ActivityLogging, ignored: IgnoreList, now: @escaping @Sendable () -> Date) {
        self.treater = treater ?? Treater(remover: NoRemoval(), log: activity, now: now)
        self.ignored = ignored
    }

    /// Whether a treatment is in progress.
    var isRunning: Bool {
        if case .treating = phase { true } else { false }
    }

    /// Picks a finding, or unpicks it. Only findings that hold items can be picked, and only while picking.
    func toggle(_ id: String, pickable: Set<String>) {
        guard phase == .picking, !stale, pickable.contains(id) else { return }
        if !picked.insert(id).inserted { picked.remove(id) }
    }

    /// Adds every Safe finding to what is picked. Careful and Risky ones are never picked for the user.
    func selectAllSafe(_ safe: Set<String>) {
        guard phase == .picking, !stale else { return }
        picked.formUnion(safe)
    }

    /// Shows the consent dialog for the items of the picked findings. Ignored findings are left out, and nothing
    /// is shown while the ignore list cannot be read.
    func review(_ items: [CleanupItem], ignored entries: Set<String>) {
        guard phase == .picking, !stale, ignored.state == .ready else { return }
        let plan = Self.plan(items.filter { picked.contains($0.findingID) }.map(\.id), items, entries)
        guard !plan.items.isEmpty else { return }
        secondConfirmed = false
        scope = picked
        phase = .confirming(plan)
    }

    /// A checkup starts. Only one that starts after the last treatment ended can bring the list back.
    func checkupStarted() {
        startedSinceEnd = !isRunning
    }

    /// A checkup was shown. If it started after the last treatment ended, its findings can be picked again; one
    /// that was running before or during the treatment changes nothing.
    func newCheckup() {
        guard startedSinceEnd else { return }
        startedSinceEnd = false
        shownSinceEnd = true
        stale = false
    }

    /// Closes the consent dialog. Nothing changes.
    func cancelReview() {
        guard case .confirming = phase else { return }
        secondConfirmed = false
        phase = .picking
    }

    /// Answers the second question for a Risky item.
    func setSecondConfirmed(_ sure: Bool) {
        guard case .confirming = phase else { return }
        secondConfirmed = sure
    }

    /// Starts the treatment the user agreed to, only if it is exactly what the dialog showed. The plan is made
    /// again from the current checkup and ignore list; if any item is missing, new, or changed its method or risk,
    /// the dialog is shown again from what is current. Nothing runs while the ignore list cannot be read, while
    /// a Risky item waits for its second answer or while a treatment runs.
    func confirm(_ items: [CleanupItem], ignored entries: Set<String>) {
        guard !isRunning, case .confirming(let shown) = phase else { return }
        guard ignored.state == .ready else {
            phase = .refused(.ignoreListUnreadable, shown)
            return
        }
        let ids = scope.map { found in items.filter { found.contains($0.findingID) }.map(\.id) }
        let plan = Self.plan(ids ?? shown.items.map(\.id), items, entries)
        guard Self.same(plan, shown) else {
            secondConfirmed = false
            phase = plan.items.isEmpty ? .picking : .confirming(plan)
            return
        }
        guard plan.confirmation == .one || secondConfirmed else { return }
        run(plan, readable: ignored.state == .ready)
    }

    /// Asks the treatment to stop once the item in progress is done.
    func stop() {
        guard case .treating(let plan, let done, false) = phase else { return }
        phase = .treating(plan, done: done, stopping: true)
        stopTask = Task { [treater] in await treater.stopAfterCurrent() }
    }

    /// Closes the result and goes back to the list, with nothing picked. The list is from before the treatment,
    /// so nothing in it can be picked until a new checkup is shown.
    func finish() {
        guard case .finished = phase else { return }
        picked = []
        showingDetails = false
        stale = !shownSinceEnd
        phase = .picking
    }

    /// Shows the consent dialog again for what is left: after a refusal, all of it; after a result, the items
    /// not yet removed. The user agrees again before anything runs.
    func retry(_ items: [CleanupItem], ignored entries: Set<String>) {
        let left: [String]
        switch phase {
        case .refused(_, let plan): left = plan.items.map(\.id)
        case .finished(let plan, let result):
            let done = Set(result.removed + result.alreadyGone)
            left = plan.items.map(\.id).filter { !done.contains($0) }
        default: return
        }
        let plan = Self.plan(left, items, entries)
        showingDetails = false
        secondConfirmed = false
        scope = nil
        phase = plan.items.isEmpty ? .picking : .confirming(plan)
    }

    /// Opens or closes the "What happened" dialog of a result.
    func showDetails(_ open: Bool) {
        guard case .finished = phase else { return }
        showingDetails = open
    }

    /// Returns once a stop asked for has reached the treater.
    func waitForStop() async {
        await stopTask?.value
    }

    /// Returns when no treatment is running.
    func wait() async {
        await stopTask?.value
        await task?.value
    }

    private func run(_ plan: TreatmentPlan, readable: Bool) {
        phase = .treating(plan, done: 0, stopping: false)
        showingDetails = false
        task = Task { [treater] in
            let stream = await treater.run(plan, ignoreListReadable: readable)
            do {
                for try await progress in stream { self.apply(progress, plan) }
            } catch Refusal.alreadyRunning {
                // Another treatment holds the treater; this one never started, so the dialog comes back.
                self.phase = .confirming(plan)
            } catch let refusal as Refusal {
                self.phase = .refused(refusal, plan)
            } catch {
                self.phase = .refused(.recordNotWritable, plan)
            }
        }
    }

    private func apply(_ progress: TreatmentProgress, _ plan: TreatmentPlan) {
        guard case .treating(_, _, let stopping) = phase else { return }
        switch progress {
        case .started: break
        case .item(let done, _, _): phase = .treating(plan, done: done, stopping: stopping)
        case .finished(let result):
            // Any checkup running now started before the treatment ended, so it cannot bring the list back.
            startedSinceEnd = false
            shownSinceEnd = false
            phase = .finished(plan, result)
        }
    }

    private static func plan(_ ids: [String], _ items: [CleanupItem], _ ignored: Set<String>) -> TreatmentPlan {
        makePlan(choosing: Set(ids), from: items, ignored: ignored)
    }

    /// Whether two plans hold the same items, each of the same size, removed the same way at the same risk.
    private static func same(_ one: TreatmentPlan, _ other: TreatmentPlan) -> Bool {
        let key = { (plan: TreatmentPlan) in Set(plan.items.map { "\($0.id) \($0.method) \($0.risk) \($0.bytes)" }) }
        return one.items.count == other.items.count && key(one) == key(other)
    }
}

/// The remover used when none is given: it removes nothing.
struct NoRemoval: Removing {
    /// Always throws `ReadError.unavailable`.
    func remove(_ location: CleanupLocation, how: RemovalMethod) async throws -> RemovalOutcome {
        throw ReadError.unavailable
    }
}

/// The activity log used when none is given. It cannot be written, so nothing is ever removed through it.
public struct NoActivityLog: ActivityLogging {
    /// A log that keeps nothing.
    public init() {}

    /// Always throws `ActivityError.unreadable`, because nothing may be removed without a record.
    public func append(_ entries: [ActivityEntry]) async throws {
        throw ActivityError.unreadable
    }

    /// Always empty.
    public func entries() async throws -> [ActivityEntry] { [] }

    /// Always nothing.
    public func freedBytes(since: Date) async throws -> Int64 { 0 }
}
