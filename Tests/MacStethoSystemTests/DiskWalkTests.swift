import Foundation
import Testing

@testable import MacStethoSystem

private let folder = URL(filePath: "/Users/example/Library/Caches/Yarn", directoryHint: .isDirectory)

private func file(_ name: String, bytes: Int64, identity: UInt64?) -> FolderEntry {
    FolderEntry(
        name: name, url: folder.appending(path: name), isFolder: false, isLink: false, bytes: bytes,
        identity: identity)
}

@Test func anItemTooLargeToSizeIsNotOfferedWithASmallerTotal() throws {
    let entries = (0..<10).map { file("made-up-\($0)", bytes: 100, identity: UInt64($0)) }
    #expect(try DiskWalk.size(of: folder, budget: 10) { _ in entries } == 1_000)
    #expect(throws: ReadProblem.tooLarge) { try DiskWalk.size(of: folder, budget: 9) { _ in entries } }
}

@Test func theSameFileIsCountedOnce() throws {
    let entries = [
        file("a", bytes: 100, identity: 7), file("b", bytes: 100, identity: 7), file("c", bytes: 5, identity: nil),
    ]
    #expect(try DiskWalk.size(of: folder) { _ in entries } == 105)
}

// A folder the test makes under the temporary folder, with made-up files, removed when done.
@Test func aHardLinkedFileCountsNothing() throws {
    let manager = FileManager.default
    let root = manager.temporaryDirectory.appending(
        path: "macstetho-size-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? manager.removeItem(at: root) }
    let linked = root.appending(path: "linked", directoryHint: .isDirectory)
    let plain = root.appending(path: "plain", directoryHint: .isDirectory)
    try manager.createDirectory(at: linked, withIntermediateDirectories: true)
    try manager.createDirectory(at: plain, withIntermediateDirectories: true)
    try Data("made up".utf8).write(to: linked.appending(path: "a.txt"))
    try manager.linkItem(at: linked.appending(path: "a.txt"), to: linked.appending(path: "b.txt"))
    try Data("made up".utf8).write(to: plain.appending(path: "c.txt"))

    #expect(try DiskWalk.size(of: linked) == 0)
    #expect(try DiskWalk.size(of: plain) > 0)
}
