import Foundation
import MacStethoCore
import Testing

private func madeUpItem(_ name: String, path: String) -> CleanupItem {
    CleanupItem(
        findingID: "developerLeftovers.buildFolders", name: name, bytes: 1_000, risk: .safe,
        method: .delete, location: CleanupLocation(url: URL(filePath: path)))
}

@Test func cleanupItemsAreNeverSaved() throws {
    let items = [
        madeUpItem("Made up app", path: "/Users/example/madeupapp/.build"),
        madeUpItem("Other made up app", path: "/Users/example/othermadeup/DerivedData"),
    ]
    let result = CheckResult(
        checkID: "a", area: .disk, outcome: .checked([]), cleanup: items)
    #expect(result.cleanup == items)
    let data = try JSONEncoder().encode(result)
    let text = try #require(String(bytes: data, encoding: .utf8))
    #expect(!text.contains("Made up app"))
    #expect(!text.contains("example"))
    #expect(try JSONDecoder().decode(CheckResult.self, from: data).cleanup == [])
}

@Test func locationNeverPrints() {
    let location = CleanupLocation(url: URL(filePath: "/Users/example/app/.build"))
    #expect(!"\(location)".contains("example"))
    #expect(!String(describing: madeUpItem("x", path: "/Users/example/app/.build")).contains("example"))
}
