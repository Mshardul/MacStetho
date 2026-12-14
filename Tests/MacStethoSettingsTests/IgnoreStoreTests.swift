import Foundation
import MacStethoCore
import MacStethoSettings
import Testing

private let entry = IgnoredFinding(
    id: "diskSpace.startupDisk", checkID: "diskSpace", title: "Startup disk running low",
    level: .needsAttention, date: Date(timeIntervalSince1970: 0))

/// A folder of its own, removed afterwards.
private func withStore(_ body: (IgnoreStore, URL) async throws -> Void) async throws {
    let folder = URL.temporaryDirectory.appending(path: "ignore-\(UUID().uuidString)")
    let file = folder.appending(path: "ignored.json")
    defer {
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: folder)
    }
    try await body(IgnoreStore(file: file), file)
}

private func write(_ text: String, to file: URL) throws {
    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file)
}

private func oldFiles(beside file: URL) throws -> [URL] {
    try FileManager.default.contentsOfDirectory(at: file.deletingLastPathComponent(), includingPropertiesForKeys: nil)
        .filter { $0.lastPathComponent.hasPrefix("ignored-old-") }
}

@Test func noFileIsAnEmptyList() async throws {
    try await withStore { store, _ in
        let entries = try await store.load()
        #expect(entries.isEmpty)
    }
}

@Test func savedEntriesComeBack() async throws {
    try await withStore { store, _ in
        try await store.save([entry])
        #expect(try await store.load() == [entry])
    }
}

@Test func theFileIsReadableByItsOwnerOnly() async throws {
    try await withStore { store, file in
        try await store.save([entry])
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        #expect(attributes[.posixPermissions] as? Int == 0o600)
    }
}

@Test(arguments: ["not json", "{}", #"{"version": 2, "entries": []}"#, #"{"version": 1}"#])
func aFileThatMakesNoSenseIsUnreadable(text: String) async throws {
    try await withStore { store, file in
        try write(text, to: file)
        await #expect(throws: (any Error).self) { try await store.load() }
    }
}

@Test func aNewerFileIsNeverWrittenOver() async throws {
    try await withStore { store, file in
        let newer = #"{"version": 2, "entries": []}"#
        try write(newer, to: file)
        await #expect(throws: (any Error).self) { try await store.save([entry]) }
        #expect(try String(contentsOf: file, encoding: .utf8) == newer)
    }
}

@Test func startingANewListKeepsTheOldFile() async throws {
    try await withStore { store, file in
        try write("not json", to: file)
        try await store.startNew()
        #expect(try await store.load().isEmpty)
        let kept = try oldFiles(beside: file).map { try String(contentsOf: $0, encoding: .utf8) }
        #expect(kept == ["not json"])
        try await store.save([entry])
        try await store.startNew()
        #expect(try oldFiles(beside: file).count == 2)
    }
}

@Test func aFailedMoveLeavesTheFile() async throws {
    try await withStore { store, file in
        try write("not json", to: file)
        let folder = file.deletingLastPathComponent().path
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder)
        await #expect(throws: (any Error).self) { try await store.startNew() }
        #expect(try String(contentsOf: file, encoding: .utf8) == "not json")
    }
}
