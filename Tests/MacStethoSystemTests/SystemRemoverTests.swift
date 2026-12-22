import Foundation
import MacStethoCore
import MacStethoTreatment
import Testing

@testable import MacStethoSystem

// The one test that touches a disk: a folder the test makes under the temporary folder, holding made-up files,
// given to the remover as its home folder. It never uses the Trash and removes the folder when done.

private struct Scratch {
    let root: URL
    let home: URL
    let outside: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "macstetho-remover-\(UUID().uuidString)", directoryHint: .isDirectory)
        home = root.appending(path: "home", directoryHint: .isDirectory)
        outside = root.appending(path: "outside", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("made up".utf8).write(to: outside.appending(path: "kept.txt"))
    }

    func exists(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))) != nil
    }

    func clean() {
        try? FileManager.default.removeItem(at: root)
    }
}

@Test func aLinkIsRemovedAsALinkAndWhatItPointsToStays() async throws {
    let scratch = try Scratch()
    defer { scratch.clean() }
    let link = scratch.home.appending(path: "cache")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: scratch.outside)
    let remover = SystemRemover(home: scratch.home)

    #expect(try await remover.remove(CleanupLocation(url: link), how: .delete) == .removed)
    #expect(!scratch.exists(link))
    #expect(scratch.exists(scratch.outside.appending(path: "kept.txt")))
    // Gone by its turn: freed nothing and did not fail.
    #expect(try await remover.remove(CleanupLocation(url: link), how: .delete) == .alreadyGone)
}

@Test func nothingIsRemovedThroughAFolderThatLeadsOutsideTheHomeFolder() async throws {
    let scratch = try Scratch()
    defer { scratch.clean() }
    let linkedFolder = scratch.home.appending(path: "Developer")
    try FileManager.default.createSymbolicLink(at: linkedFolder, withDestinationURL: scratch.outside)
    let remover = SystemRemover(home: scratch.home)

    await #expect(throws: RemovalRefusal.leadsOutsideHome) {
        try await remover.remove(CleanupLocation(url: linkedFolder.appending(path: "kept.txt")), how: .delete)
    }
    await #expect(throws: RemovalRefusal.homeItself) {
        try await remover.remove(CleanupLocation(url: scratch.home), how: .delete)
    }
    #expect(scratch.exists(scratch.outside.appending(path: "kept.txt")))
}
