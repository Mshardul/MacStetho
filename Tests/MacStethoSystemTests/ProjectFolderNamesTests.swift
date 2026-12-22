import Foundation
import Testing

@testable import MacStethoSystem

// Made-up names against a made-up home folder. Nothing here reads the disk: links are resolved by a table.

private let home = URL(filePath: "/Users/example", directoryHint: .isDirectory)

private func resolved(_ names: [String], links: [String: String] = [:]) -> [String] {
    let urls = ProjectFolderNames.resolve(names, home: home) { url in
        let path = "/" + url.standardizedFileURL.pathComponents.dropFirst().joined(separator: "/")
        return links[path].map { URL(filePath: $0, directoryHint: .isDirectory) } ?? url
    }
    return urls.map { "/" + $0.pathComponents.dropFirst().joined(separator: "/") }
}

@Test func plainNamesBecomePlacesUnderTheHomeFolder() {
    #expect(
        resolved(["Developer", "Documents/GitHub", "My Projects"]) == [
            "/Users/example/Developer", "/Users/example/Documents/GitHub", "/Users/example/My Projects",
        ])
}

@Test func namesThatCouldLeadOutsideTheHomeFolderAreDropped() {
    let names = [
        "/Users/example/x", "../x", "a/../../x", "a/../b", "~/x", "~", "", "   ", ".", "./", "..", "a\nb", "a\u{0}b",
    ]
    #expect(resolved(names).isEmpty)
}

@Test func theSameFolderNamedTwiceIsKeptOnce() {
    #expect(resolved(["Developer", "Developer/", "./Developer", "Developer//"]) == ["/Users/example/Developer"])
}

@Test func aLinkLeadingOutsideTheHomeFolderIsDropped() {
    let links = [
        "/Users/example/Linked": "/Volumes/External/Linked",
        "/Users/example/Work": "/Users/example/Elsewhere/Work",
        "/Users/example/Loop": "/Users/example",
    ]
    #expect(resolved(["Linked", "Work", "Loop"], links: links) == ["/Users/example/Elsewhere/Work"])
}

@Test func aLinkToAFolderAlreadyListedIsKeptOnce() {
    let links = ["/Users/example/Code": "/Users/example/Developer"]
    #expect(resolved(["Developer", "Code"], links: links) == ["/Users/example/Developer"])
}
