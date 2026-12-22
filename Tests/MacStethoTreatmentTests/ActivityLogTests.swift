import CryptoKit
import Foundation
import MacStethoCore
import MacStethoHistory
import MacStethoTreatment
import Synchronization
import Testing

private let madeUpTime = Date(timeIntervalSince1970: 1_800_000_000)

/// A made-up key provider: it has a key, and can be locked.
private final class FakeKeys: KeyProviding {
    private let locked = Mutex(false)
    private let key = Mutex<SymmetricKey>(SymmetricKey(size: .bits256))

    func existingKey() async throws -> SymmetricKey? {
        if locked.withLock({ $0 }) { throw HistoryError.notAvailableNow }
        return key.withLock { $0 }
    }

    func createKey() async throws -> SymmetricKey {
        key.withLock { $0 }
    }

    func lock() { locked.withLock { $0 = true } }
}

private func withFolder(_ body: (URL) async throws -> Void) async throws {
    let root = URL.temporaryDirectory.appending(path: "activity-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    try await body(root.appending(path: "Activity"))
}

private func entry(
    _ seconds: Double, _ result: ActivityEntry.Result = .removed, bytes: Int64 = 10, method: RemovalMethod = .delete
) -> ActivityEntry {
    ActivityEntry(
        at: madeUpTime.addingTimeInterval(seconds), findingID: "dev", name: "project-a", bytes: bytes,
        method: method, result: result)
}

private func log(_ folder: URL, _ keys: any KeyProviding) -> EncryptedActivityLog {
    EncryptedActivityLog(folder: folder, key: keys, now: { madeUpTime })
}

private func asideNames(in folder: URL) -> [String] {
    let all = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    return all.filter { $0.hasPrefix("activity-aside-") }
}

@Test func logRoundTrips() async throws {
    try await withFolder { folder in
        let keys = FakeKeys()
        try await log(folder, keys).append([
            entry(0), entry(5, .alreadyGone, bytes: 99), entry(9, .started, bytes: 0),
            entry(12, bytes: 77, method: .trash),
        ])
        let again = log(folder, keys)
        #expect(try await again.entries().count == 4)
        #expect(try await again.freedBytes(since: madeUpTime) == 10)
        #expect(try await again.freedBytes(since: madeUpTime.addingTimeInterval(1)) == 0)
    }
}

@Test func unreadableLogIsSetAsideNotOverwritten() async throws {
    try await withFolder { folder in
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let junk = Data("not a log".utf8)
        try junk.write(to: folder.appending(path: "activity.bin"))
        let one = log(folder, FakeKeys())
        try await one.append([entry(0)])
        let aside = asideNames(in: folder)
        #expect(aside.count == 1)
        #expect(try Data(contentsOf: folder.appending(path: aside[0])) == junk)
        #expect(try await one.entries().count == 1)
    }
}

@Test func afterThreeSetAsideFilesTheLogPausesAndAppendThrows() async throws {
    try await withFolder { folder in
        let one = log(folder, FakeKeys())
        for round in 0..<3 {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("junk \(round)".utf8).write(to: folder.appending(path: "activity.bin"))
            try await one.append([entry(Double(round))])
        }
        try Data("junk 3".utf8).write(to: folder.appending(path: "activity.bin"))
        await #expect(throws: ActivityError.unreadable) { try await one.append([entry(9)]) }
        #expect(try Data(contentsOf: folder.appending(path: "activity.bin")) == Data("junk 3".utf8))
    }
}

@Test func lockedKeyChangesNothing() async throws {
    try await withFolder { folder in
        let keys = FakeKeys()
        let one = log(folder, keys)
        try await one.append([entry(0)])
        let before = try Data(contentsOf: folder.appending(path: "activity.bin"))
        keys.lock()
        await #expect(throws: ActivityError.notAvailableNow) { try await one.append([entry(1)]) }
        await #expect(throws: ActivityError.notAvailableNow) { try await one.entries() }
        #expect(try Data(contentsOf: folder.appending(path: "activity.bin")) == before)
        #expect(asideNames(in: folder).isEmpty)
    }
}

@Test func logKeepsOnlyTheNewestEntries() async throws {
    try await withFolder { folder in
        let one = log(folder, FakeKeys())
        try await one.append((0...ActivityLimits.newestKept).map { entry(Double($0)) })
        let kept = try await one.entries()
        #expect(kept.count == ActivityLimits.newestKept)
        #expect(kept.map(\.at).min() == madeUpTime.addingTimeInterval(1))
    }
}
