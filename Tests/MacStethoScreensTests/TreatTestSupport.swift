import Foundation
import MacStethoCore
import MacStethoScreens
import MacStethoSettings
import MacStethoTreatment
import Synchronization
import Testing

/// The made-up items the next checkup finds. A test can change them between checkups.
final class MadeUpItems: Sendable {
    private let held: Mutex<[CleanupItem]>

    init(_ items: [CleanupItem]) { held = Mutex(items) }

    var items: [CleanupItem] {
        get { held.withLock { $0 } }
        set { held.withLock { $0 = newValue } }
    }
}

/// A made-up Developer leftovers check: one finding per finding id, holding the items given. Reads nothing.
struct FakeLeftovers: Check {
    let source: MadeUpItems
    let titles: [String: String]
    let id = "developerLeftovers"
    let area = Area.disk
    let name: StaticString = "developer leftovers"

    func collect() async throws -> [CleanupItem] { source.items }

    func judge(_ facts: [CleanupItem]) -> [Finding] {
        var order: [String] = []
        for item in facts where !order.contains(item.findingID) { order.append(item.findingID) }
        return order.map { id in
            let inside = facts.filter { $0.findingID == id }
            let risks = Set(inside.map(\.risk))
            let risk: Risk = risks.contains(.risky) ? .risky : risks.contains(.careful) ? .careful : .safe
            let bytes = inside.reduce(0) { $0 + $1.bytes }
            return Finding(
                id: id, area: .disk, level: .needsAttention, title: titles[id] ?? id, explanation: "Made up.",
                metrics: [Metric(name: "bytes", value: Double(bytes), unit: .bytes)],
                actions: [Action(id: "treat.\(id)", title: "Clean up", risk: risk)])
        }
    }

    func cleanup(_ facts: [CleanupItem]) -> [CleanupItem] { facts }
}

/// A made-up item at a made-up place under `/Users/example`. Nothing there is ever touched.
func madeUpItem(
    _ name: String, finding: String, gigabytes: Double, risk: Risk = .safe, method: RemovalMethod = .delete,
    path: String? = nil
) -> CleanupItem {
    CleanupItem(
        findingID: finding, name: name, bytes: Int64(gigabytes * 1_000_000_000), risk: risk, method: method,
        location: CleanupLocation(url: URL(filePath: path ?? "/Users/example/Developer/\(name)/.build")))
}

/// A made-up remover. It removes nothing on disk; it records the names it was asked about, and fails the
/// names it is told to.
actor FakeRemover: Removing {
    struct Failure: Error {}

    private let gate: Gate?
    private let names: [URL: String]
    private let failing: Set<String>
    private(set) var asked: [String] = []

    init(_ items: [CleanupItem], gate: Gate? = nil, failing: Set<String> = []) {
        self.gate = gate
        self.failing = failing
        names = Dictionary(items.map { ($0.location.url, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    func remove(_ location: CleanupLocation, how: RemovalMethod) async throws -> RemovalOutcome {
        let name = names[location.url] ?? "?"
        asked.append(name)
        await gate?.pass()
        if failing.contains(name) { throw Failure() }
        return .removed
    }
}

/// A made-up activity log kept in memory. It can fail from a chosen append on.
actor FakeActivityLog: ActivityLogging {
    private let failingFrom: Int?
    private var appends = 0
    private(set) var kept: [ActivityEntry] = []

    init(failingFrom: Int? = nil) { self.failingFrom = failingFrom }

    func append(_ entries: [ActivityEntry]) async throws {
        defer { appends += 1 }
        if let failingFrom, appends >= failingFrom { throw ActivityError.unreadable }
        kept += entries
    }

    func entries() async throws -> [ActivityEntry] { kept }

    func freedBytes(since: Date) async throws -> Int64 { 0 }
}

/// A model that has run a checkup with a made-up disk (98 GB free) and the made-up items, and shows Prescription.
@MainActor
func treatModel(
    _ items: [CleanupItem], titles: [String: String] = [:], remover: FakeRemover,
    log: FakeActivityLog = FakeActivityLog(), store: FakeStore = FakeStore(), source: MadeUpItems? = nil,
    gate: Gate? = nil
) async -> ScanModel {
    let now: @Sendable () -> Date = { Date(timeIntervalSince1970: 0) }
    let found = source ?? MadeUpItems(items)
    let model = ScanModel(
        settings: { _ in LoadedSettings(settings: .default, problems: []) },
        checks: { _ in [FakeDisk(gate: gate), FakeLeftovers(source: found, titles: titles)] },
        machine: FakeMachine(), ignored: store, preferences: FakePreferences(),
        treater: Treater(remover: remover, log: log, now: now), activity: log, minimumCheckingTime: .zero, now: now)
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    model.send(.select(.treat))
    return model
}

/// Waits, a little at a time, until the condition holds. Fails the test if it still does not after about five
/// seconds.
@MainActor
func eventually(
    _ condition: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation
) async throws {
    for _ in 0..<1000 where !condition() { try await Task.sleep(for: .milliseconds(5)) }
    if !condition() { Issue.record("The condition never held.", sourceLocation: sourceLocation) }
}

/// Every string the Prescription page shows now: its content, title and subtitle.
@MainActor
func treatWords(_ model: ScanModel) -> [String] {
    let content = model.content()
    return allStrings(content.treat) + [content.title, content.subtitle]
}

/// Every string held anywhere inside a value.
func allStrings(_ value: Any) -> [String] {
    if let text = value as? String { return [text] }
    return Mirror(reflecting: value).children.flatMap { allStrings($0.value) }
}
