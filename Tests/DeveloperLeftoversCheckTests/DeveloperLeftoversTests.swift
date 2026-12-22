import DeveloperLeftoversCheck
import Foundation
import MacStethoCore
import MacStethoSettings
import Testing

private struct FakeCaches: CacheReading {
    var found: [CacheFound] = []
    var error: ReadError?

    func caches() async throws -> [CacheFound] {
        if let error { throw error }
        return found
    }
}

private struct FakeBuilds: BuildFolderFinding {
    var found: [BuildFolderFound] = []
    var error: ReadError?

    func buildFolders(in folders: [URL]) async throws -> [BuildFolderFound] {
        if let error { throw error }
        // Like a scanner given overlapping folders: each folder reports everything it can reach.
        return folders.flatMap { _ in found }
    }
}

private let developer = URL(filePath: "/Users/example/Developer")

private func build(
    _ project: String, _ folder: String = "node_modules", siblings: Set<String> = ["package.json"],
    isLink: Bool = false, bytes: Int64 = 1_000
) -> BuildFolderFound {
    BuildFolderFound(
        project: project, folder: folder, siblings: siblings,
        location: developer.appending(path: "\(project)/\(folder)"), bytes: bytes, isLink: isLink)
}

private func run(
    caches: [CacheFound] = [], builds: [BuildFolderFound] = [], folders: [URL] = [developer]
) async -> CheckResult {
    await DeveloperLeftoversCheck(
        caches: FakeCaches(found: caches), builds: FakeBuilds(found: builds), folders: folders
    ).run()
}

private func findings(_ result: CheckResult) -> [Finding] {
    guard case .checked(let found) = result.outcome else { return [] }
    return found
}

@Test func markedBuildFolderIsSafe() async {
    let result = await run(builds: [build("app")])
    let found = findings(result)
    #expect(found.map(\.id) == ["developer.build.marked"])
    #expect(found.first?.actions == [Action(id: "treat.developer.build.marked", title: "Clean up", risk: .safe)])
    #expect(result.cleanup.map(\.risk) == [.safe])
    #expect(result.cleanup.map(\.method) == [.delete])
    #expect(result.cleanup.map(\.name) == ["app"])
}

@Test func unmarkedBuildFolderIsCarefulAndToTrash() async {
    let result = await run(builds: [build("site", "dist", siblings: ["index.html"])])
    #expect(findings(result).map(\.id) == ["developer.build.other"])
    #expect(findings(result).first?.actions.first?.risk == .careful)
    #expect(result.cleanup.map(\.risk) == [.careful])
    #expect(result.cleanup.map(\.method) == [.trash])
}

@Test func markerThatDoesNotMatchTheNameIsCareful() {
    #expect(Recognition.risk(folder: "target", siblings: ["package.json"], isLink: false) == .careful)
    #expect(Recognition.risk(folder: ".build", siblings: ["Package.swift"], isLink: false) == .safe)
    #expect(Recognition.risk(folder: "target", siblings: ["Cargo.toml"], isLink: false) == .safe)
}

@Test func linkIsNeverSafe() async {
    let result = await run(builds: [build("app", isLink: true)])
    #expect(findings(result).map(\.id) == ["developer.build.other"])
    #expect(result.cleanup.map(\.risk) == [.careful])
    #expect(result.cleanup.map(\.method) == [.trash])
}

@Test func overlappingFoldersCountOnce() async {
    let overlapping = [developer, developer.appending(path: "app")]
    let result = await run(builds: [build("app", bytes: 700)], folders: overlapping)
    #expect(result.cleanup.count == 1)
    #expect(findings(result).first?.metrics == [Metric(name: "bytes", value: 700, unit: .bytes)])
}

@Test func cachesAreSafeAndDeleted() async {
    let caches = [
        CacheFound(kind: .npm, location: URL(filePath: "/Users/example/.npm"), bytes: 5_000, isLink: false),
        CacheFound(
            kind: .xcodeBuildData, location: URL(filePath: "/Users/example/xcode"), bytes: 9_000, isLink: false),
        CacheFound(kind: .pnpmStore, location: URL(filePath: "/Users/example/pnpm"), bytes: 2_000, isLink: false),
    ]
    let result = await run(caches: caches)
    #expect(
        Set(findings(result).map(\.id))
            == ["developer.cache.npm", "developer.cache.xcodeBuildData", "developer.cache.pnpmStore"])
    #expect(findings(result).allSatisfy { $0.actions.first?.risk == .safe })
    #expect(result.cleanup.allSatisfy { $0.risk == .safe && $0.method == .delete })
}

@Test func nothingFoundGivesNoFindings() async {
    let result = await run()
    #expect(findings(result).isEmpty)
    #expect(result.cleanup.isEmpty)
}

@Test func bothReadersUnreadableIsCouldNotCheck() async {
    let check = DeveloperLeftoversCheck(
        caches: FakeCaches(error: .permissionDenied), builds: FakeBuilds(error: .unavailable), folders: [developer])
    #expect(await check.run().outcome == .couldNotCheck(.permissionDenied))
}

@Test func aRefusedProjectFolderSearchKeepsTheCaches() async {
    let npm = CacheFound(kind: .npm, location: URL(filePath: "/Users/example/.npm"), bytes: 5_000, isLink: false)
    let check = DeveloperLeftoversCheck(
        caches: FakeCaches(found: [npm]), builds: FakeBuilds(error: .permissionDenied), folders: [developer])
    let result = await check.run()
    #expect(findings(result).map(\.id) == ["developer.cache.npm"])
    #expect(result.cleanup.map(\.name) == ["npm cache"])
}

@Test func anItemInsideAnotherIsCountedOnce() async {
    let outer = build("app", bytes: 1_000)
    let inner = BuildFolderFound(
        project: "left", folder: "node_modules", siblings: ["package.json"],
        location: developer.appending(path: "app/node_modules/left/node_modules"), bytes: 400, isLink: false)
    let result = await run(builds: [inner, outer])
    #expect(result.cleanup.map(\.name) == ["app"])
    #expect(findings(result).first?.metrics == [Metric(name: "bytes", value: 1_000, unit: .bytes)])
}

@Test func symlinkedCacheIsNeverSafe() async {
    let link = CacheFound(kind: .npm, location: URL(filePath: "/Users/example/.npm"), bytes: 5_000, isLink: true)
    let result = await run(caches: [link])
    #expect(findings(result).map(\.id) == ["developer.cache.npm"])
    #expect(findings(result).first?.actions.first?.risk == .careful)
    #expect(result.cleanup.map(\.risk) == [.careful])
    #expect(result.cleanup.map(\.method) == [.trash])
}

@Test func findingsHoldNoPathAndSplitByMarker() async {
    let builds = [build("app"), build("site", "dist", siblings: [])]
    let result = await run(builds: builds)
    let text = findings(result).map { $0.title + $0.explanation }.joined()
    #expect(!text.contains("/Users"))
    #expect(!text.contains("example"))
    #expect(findings(result).map(\.id) == ["developer.build.marked", "developer.build.other"])
}
