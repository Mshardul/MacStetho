import Foundation
import Testing

@testable import MacStethoSystem

// Made-up places only. Nothing here reads or touches the disk.

private let home = URL(filePath: "/Users/example", directoryHint: .isDirectory)

private func refusal(_ path: String, home: URL = home) -> RemovalRefusal? {
    do {
        try RemovalGuard.check(URL(filePath: path), home: home)
        return nil
    } catch {
        return error
    }
}

@Test func placesInsideTheHomeFolderAreAllowed() {
    #expect(refusal("/Users/example/Library/Caches/Yarn") == nil)
    #expect(refusal("/Users/example/Developer/app/node_modules/") == nil)
    #expect(refusal("/Users/example/.npm") == nil)
    // A name that only looks like a link is just a name.
    #expect(refusal("/Users/example/Developer/app/node_modules -> etc") == nil)
}

@Test func theHomeFolderItselfAndAnythingNearTheTopAreRefused() {
    #expect(refusal("/Users/example") == .homeItself)
    #expect(refusal("/Users/example/") == .homeItself)
    #expect(refusal("/Users/example/.") == .homeItself)
    #expect(refusal("/") == .tooHigh)
    #expect(refusal("/Users") == .tooHigh)
    #expect(refusal("/Users/") == .tooHigh)
}

@Test func placesOutsideTheHomeFolderAreRefused() {
    #expect(refusal("/Users/other/Developer") == .outsideHome)
    // A sibling whose name starts like the home folder's is still outside it.
    #expect(refusal("/Users/example2/Developer") == .outsideHome)
    #expect(refusal("/Users/examples/x") == .outsideHome)
    #expect(refusal("/Users/examples") == .tooHigh)
    #expect(refusal("/Volumes/External/Developer/node_modules") == .outsideHome)
    #expect(refusal("/private/var/folders/x") == .outsideHome)
}

@Test func climbingUpIsRefusedEvenWhenItWouldLandInside() {
    #expect(refusal("/Users/example/a/../../other/x") == .climbsUp)
    #expect(refusal("/Users/example/..") == .climbsUp)
    #expect(refusal("/Users/example/a/../b") == .climbsUp)
    #expect(refusal("/Users/example/x", home: URL(filePath: "/Users/example/a/..")) == .climbsUp)
}

@Test func aHomeFolderNearTheTopAllowsNothing() {
    #expect(refusal("/a/b/c", home: URL(filePath: "/")) == .tooHigh)
    #expect(refusal("/Users/x/y", home: URL(filePath: "/Users")) == .tooHigh)
}

@Test func onlyFilesOnThisMacAreAllowed() throws {
    let web = try #require(URL(string: "https://example.com/Users/example/x"))
    #expect(throws: RemovalRefusal.notAFile) { try RemovalGuard.check(web, home: home) }
}

@Test func aFolderThatLeadsOutsideTheHomeFolderThroughALinkIsRefused() {
    #expect(throws: Never.self) { try RemovalGuard.checkReal(parent: home, home: home) }
    #expect(throws: Never.self) {
        try RemovalGuard.checkReal(parent: URL(filePath: "/Users/example/Developer/app"), home: home)
    }
    #expect(throws: RemovalRefusal.leadsOutsideHome) {
        try RemovalGuard.checkReal(parent: URL(filePath: "/Volumes/External/app"), home: home)
    }
    #expect(throws: RemovalRefusal.leadsOutsideHome) {
        try RemovalGuard.checkReal(parent: URL(filePath: "/Users"), home: home)
    }
}
