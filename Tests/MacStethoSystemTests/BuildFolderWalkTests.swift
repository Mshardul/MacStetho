import DeveloperLeftoversCheck
import Foundation
import MacStethoCore
import Testing

@testable import MacStethoSystem

// A made-up tree of folders. Nothing here reads the disk.

private enum Kind { case folder, file, link }

private final class Tree {
    private var children: [String: [FolderEntry]] = [:]
    private var denied: Set<String> = []
    private(set) var sized: [String] = []

    func add(_ path: String, _ kind: Kind) {
        let url = URL(filePath: path)
        let parent = Self.key(url.deletingLastPathComponent())
        if children[parent] == nil, parent != "/" { add(parent, .folder) }
        children[parent, default: []].append(
            FolderEntry(
                name: url.lastPathComponent, url: url, isFolder: kind == .folder, isLink: kind == .link,
                bytes: kind == .file ? 10 : 0))
        if kind == .folder, children[Self.key(url)] == nil { children[Self.key(url)] = [] }
    }

    func deny(_ path: String) {
        denied.insert(Self.key(URL(filePath: path)))
    }

    func walk() -> BuildFolderWalk {
        BuildFolderWalk(
            names: Recognition.buildFolderNames,
            list: { url in
                let key = Self.key(url)
                if self.denied.contains(key) { throw ReadProblem.noPermission }
                guard let found = self.children[key] else { throw ReadProblem.missing }
                return found
            },
            size: { url in
                self.sized.append(Self.key(url))
                return 1_000
            })
    }

    static func key(_ url: URL) -> String {
        "/" + url.standardizedFileURL.pathComponents.dropFirst().joined(separator: "/")
    }
}

private func url(_ path: String) -> URL { URL(filePath: path, directoryHint: .isDirectory) }

private func appTree() -> Tree {
    let tree = Tree()
    tree.add("/Users/example/Developer", .folder)
    tree.add("/Users/example/Developer/app", .folder)
    tree.add("/Users/example/Developer/app/package.json", .file)
    tree.add("/Users/example/Developer/app/node_modules", .folder)
    tree.add("/Users/example/Developer/app/node_modules/left/node_modules", .folder)
    tree.add("/Users/example/Developer/app/.git", .folder)
    tree.add("/Users/example/Developer/app/.git/target", .folder)
    return tree
}

@Test func overlappingFoldersFindEachBuildFolderOnce() throws {
    for roots in [
        ["/Users/example/Developer", "/Users/example/Developer/app"],
        ["/Users/example/Developer/app", "/Users/example/Developer"],
    ] {
        let tree = appTree()
        let found = try tree.walk().find(in: roots.map(url))
        #expect(found.count == 1)
        let build = try #require(found.first)
        #expect(build.project == "app")
        #expect(build.folder == "node_modules")
        #expect(build.siblings == ["package.json", ".git"])
        #expect(build.bytes == 1_000)
        #expect(!build.isLink)
        // Never into the build folder it found, nor into `.git`.
        #expect(tree.sized == ["/Users/example/Developer/app/node_modules"])
    }
}

@Test func aLinkedBuildFolderIsFlaggedAndNeverSized() throws {
    let tree = Tree()
    tree.add("/Users/example/Developer/site", .folder)
    tree.add("/Users/example/Developer/site/package.json", .file)
    tree.add("/Users/example/Developer/site/node_modules", .link)
    tree.add("/Users/example/Developer/linked", .link)
    let found = try tree.walk().find(in: [url("/Users/example/Developer")])
    #expect(found.count == 1)
    #expect(found.first?.isLink == true)
    #expect(found.first?.bytes == 0)
    #expect(tree.sized.isEmpty)
}

@Test func theSearchStaysShallowAndSkipsMissingFolders() throws {
    let tree = Tree()
    tree.add("/Users/example/Developer/a/b/c/.build", .folder)
    tree.add("/Users/example/Developer/a/b/c/d/.build", .folder)
    let found = try tree.walk().find(in: [url("/Users/example/Missing"), url("/Users/example/Developer")])
    #expect(found.map(\.project) == ["c"])
}

@Test func onlyWhenEveryFolderIsRefusedIsItPermissionDenied() throws {
    let tree = appTree()
    tree.deny("/Users/example/Projects")
    #expect(try tree.walk().find(in: [url("/Users/example/Projects"), url("/Users/example/Developer")]).count == 1)
    tree.deny("/Users/example/Developer")
    #expect(throws: ReadError.permissionDenied) {
        try tree.walk().find(in: [url("/Users/example/Projects"), url("/Users/example/Developer")])
    }
}

@Test func aHugeFolderStopsTheSearch() throws {
    let tree = Tree()
    for index in 0...BuildFolderWalk.entryCap { tree.add("/Users/example/Developer/file\(index)", .file) }
    tree.add("/Users/example/Developer/app/node_modules", .folder)
    #expect(try tree.walk().find(in: [url("/Users/example/Developer")]).isEmpty)
}
