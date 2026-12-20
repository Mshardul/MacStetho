import Foundation
import MacStethoSettings
import Testing

/// A seen-list file in a folder of its own, removed afterwards.
private func withFile(_ body: (URL) async throws -> Void) async throws {
    let folder = URL.temporaryDirectory.appending(path: "startup-seen-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try await body(folder.appending(path: "startup-seen.json"))
}

@Test func aMissingSeenListIsAFirstRun() async throws {
    try await withFile { file in
        let store = StartupSeenStore(file: file)
        let loaded = try await store.load()
        #expect(loaded == nil)
    }
}

@Test func aSavedSeenListIsReadBack() async throws {
    try await withFile { file in
        let store = StartupSeenStore(file: file)
        let seen = StartupSeen(baselineTaken: true, labelsOn: ["com.example.photo.updater"])
        try await store.save(seen)
        let loaded = try await StartupSeenStore(file: file).load()
        #expect(loaded == seen)
    }
}

@Test func anUnreadableSeenListIsLeftAlone() async throws {
    try await withFile { file in
        let text = "not json"
        try Data(text.utf8).write(to: file)
        let store = StartupSeenStore(file: file)
        await #expect(throws: (any Error).self) { try await store.load() }
        #expect(try String(contentsOf: file, encoding: .utf8) == text)
        await #expect(throws: (any Error).self) {
            try await store.save(StartupSeen(baselineTaken: true, labelsOn: ["com.example.photo.updater"]))
        }
        #expect(try String(contentsOf: file, encoding: .utf8) == text)
    }
}
