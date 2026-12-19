import Foundation
import MacStethoSettings
import Testing

/// A preferences file in a folder of its own, removed afterwards.
private func withFile(_ body: (URL) async throws -> Void) async throws {
    let folder = URL.temporaryDirectory.appending(path: "preferences-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try await body(folder.appending(path: "preferences.json"))
}

@Test func aSavedChoiceIsReadBack() async throws {
    try await withFile { file in
        let store = PreferenceStore(file: file)
        #expect(try await store.load() == Preferences(moodFollowsMac: true))
        try await store.save(Preferences(moodFollowsMac: false))
        #expect(try await PreferenceStore(file: file).load().moodFollowsMac == false)
    }
}

@Test func aFileSavedBeforeHistoryStillLoadsWithHistoryOn() async throws {
    try await withFile { file in
        try Data(#"{"version":1,"moodFollowsMac":false}"#.utf8).write(to: file)
        let store = PreferenceStore(file: file)
        #expect(try await store.load() == Preferences(moodFollowsMac: false, keepHistory: true))
        try await store.save(Preferences(moodFollowsMac: false, keepHistory: false))
        #expect(try await PreferenceStore(file: file).load().keepHistory == false)
    }
}

@Test(arguments: ["not json", #"{"version":2,"moodFollowsMac":false}"#])
func aPreferencesFileThatCannotBeReadIsLeftAlone(text: String) async throws {
    try await withFile { file in
        try Data(text.utf8).write(to: file)
        let store = PreferenceStore(file: file)
        await #expect(throws: (any Error).self) { try await store.load() }
        await #expect(throws: (any Error).self) { try await store.save(Preferences()) }
        #expect(try String(contentsOf: file, encoding: .utf8) == text)
    }
}
