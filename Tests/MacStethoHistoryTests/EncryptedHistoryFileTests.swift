import CryptoKit
import Foundation
import MacStethoHistory
import MacStethoSettings
import Synchronization
import Testing

/// A made-up key provider: it can have a key, lack one, or be locked.
private final class FakeKeys: KeyProviding {
    enum Mode { case available, missing, locked }

    private let mode: Mutex<Mode>
    private let key: Mutex<SymmetricKey?>

    init(_ mode: Mode = .available, key: SymmetricKey? = SymmetricKey(size: .bits256)) {
        self.mode = Mutex(mode)
        self.key = Mutex(key)
    }

    func existingKey() async throws -> SymmetricKey? {
        switch mode.withLock({ $0 }) {
        case .locked: throw HistoryError.notAvailableNow
        case .missing: return nil
        case .available: return key.withLock { $0 }
        }
    }

    func createKey() async throws -> SymmetricKey {
        let fresh = SymmetricKey(size: .bits256)
        key.withLock { $0 = fresh }
        mode.withLock { $0 = .available }
        return fresh
    }
}

private func withFolder(_ body: (URL) async throws -> Void) async throws {
    let folder = URL.temporaryDirectory.appending(path: "history-\(UUID().uuidString)").appending(path: "History")
    defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
    try await body(folder)
}

private func point(_ daysAgo: Double, name: String = "Secret node") -> HistoryPoint {
    HistoryPoint(
        takenAt: madeUpTime.addingTimeInterval(-daysAgo * 86_400),
        readings: [HistoryReading(checkID: "memory", name: "usedBytes", value: 5_000, unit: .bytes)],
        processes: [
            HistoryProcess(name: name, startedAt: madeUpTime, ownerName: nil, percent: nil, bytes: 9, port: nil)
        ])
}

private func file(_ folder: URL, keys: any KeyProviding) -> EncryptedHistoryFile {
    EncryptedHistoryFile(folder: folder, key: keys, now: { madeUpTime })
}

private func names(in folder: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
}

@Test func lockedKeychainChangesNothing() async throws {
    try await withFolder { folder in
        let keys = FakeKeys()
        let first = file(folder, keys: keys)
        _ = try await first.append(point(2), limits: .default)
        _ = try await first.append(point(1), limits: .default)
        let before = try Data(contentsOf: folder.appending(path: "history.bin"))
        let filesBefore = names(in: folder)

        let locked = file(folder, keys: FakeKeys(.locked))
        await #expect(throws: HistoryError.notAvailableNow) { try await locked.points(since: .distantPast) }
        await #expect(throws: HistoryError.notAvailableNow) { try await locked.append(point(0), limits: .default) }
        #expect(await locked.summary().state == .notAvailableNow)
        #expect(try Data(contentsOf: folder.appending(path: "history.bin")) == before)
        #expect(names(in: folder) == filesBefore)

        let again = try await file(folder, keys: keys).points(since: .distantPast)
        #expect(again.count == 2)
    }
}

@Test func aMissingKeyOrAWrongKeySetsTheFileAsideAndStartsNew() async throws {
    for keys in [FakeKeys(.missing, key: nil), FakeKeys(.available)] {
        try await withFolder { folder in
            _ = try await file(folder, keys: FakeKeys()).append(point(1), limits: .default)
            let old = try Data(contentsOf: folder.appending(path: "history.bin"))
            let opened = file(folder, keys: keys)
            #expect(try await opened.points(since: .distantPast).isEmpty)
            let aside = names(in: folder).filter { $0.hasPrefix("history-aside-") }
            #expect(aside.count == 1)
            #expect(try Data(contentsOf: folder.appending(path: aside[0])) == old)
            #expect(await opened.summary().state == .olderSetAside)
            let summary = try await opened.append(point(0), limits: .default)
            #expect(summary.pointCount == 1)
            #expect(try await opened.points(since: .distantPast).count == 1)
        }
    }
}

@Test func afterThreeSetAsideFilesTheNextUnreadableOneIsLeftAloneAndNothingIsDeleted() async throws {
    try await withFolder { folder in
        for _ in 0..<3 {
            _ = try await file(folder, keys: FakeKeys()).append(point(1), limits: .default)
            _ = try await file(folder, keys: FakeKeys()).points(since: .distantPast)
        }
        let aside = names(in: folder).filter { $0.hasPrefix("history-aside-") }
        #expect(aside.count == 3)

        // A fourth history that cannot be opened stays where it is, and nothing is written over it.
        _ = try await file(folder, keys: FakeKeys()).append(point(1), limits: .default)
        let path = folder.appending(path: "history.bin")
        let before = try Data(contentsOf: path)
        let stuck = file(folder, keys: FakeKeys())
        #expect(try await stuck.points(since: .distantPast).isEmpty)
        #expect(await stuck.summary().state == .pausedUntilCleared)
        _ = try await stuck.append(point(0), limits: .default)
        #expect(try Data(contentsOf: path) == before)
        #expect(names(in: folder).filter { $0.hasPrefix("history-aside-") } == aside)

        // Clearing is the way out.
        try await stuck.clear()
        #expect(await stuck.summary().state == .ready)
        _ = try await stuck.append(point(0), limits: .default)
        #expect(try await stuck.points(since: .distantPast).count == 1)
    }
}

@Test func historyRoundTripsAndIsNotReadableAsPlainText() async throws {
    try await withFolder { folder in
        let keys = FakeKeys()
        let store = file(folder, keys: keys)
        _ = try await store.append(point(2), limits: .default)
        _ = try await store.append(point(1), limits: .default)
        let read = try await file(folder, keys: keys).points(since: .distantPast)
        #expect(read == [point(2), point(1)])

        let path = folder.appending(path: "history.bin")
        let raw = try Data(contentsOf: path)
        // Bytes that are not text read as nothing, so look at them as Latin-1, which keeps every byte.
        let text = try #require(String(bytes: raw, encoding: .isoLatin1))
        #expect(!text.contains("Secret node") && !text.contains("usedBytes"))
        let fileMode = try FileManager.default.attributesOfItem(atPath: path.path)[.posixPermissions] as? Int
        let folderMode = try FileManager.default.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int
        #expect(fileMode == 0o600 && folderMode == 0o700)

        // A changed byte fails the check, so the file is set aside and not read wrongly.
        var changed = raw
        changed[changed.count - 1] ^= 0xFF
        try changed.write(to: path)
        #expect(try await file(folder, keys: keys).points(since: .distantPast).isEmpty)
        #expect(names(in: folder).contains { $0.hasPrefix("history-aside-") })
    }
}

@Test func clearRemovesPointsAndSetAsideFiles() async throws {
    try await withFolder { folder in
        _ = try await file(folder, keys: FakeKeys()).append(point(1), limits: .default)
        let store = file(folder, keys: FakeKeys())
        _ = try await store.points(since: .distantPast)
        #expect(names(in: folder).contains { $0.hasPrefix("history-aside-") })
        try await store.clear()
        #expect(!names(in: folder).contains { $0.hasPrefix("history") })
        #expect(await store.summary().state == .ready)
    }
}
