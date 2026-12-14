import AppKit
import MacStethoUI
import SwiftUI
import Testing

@MainActor @Test func aViewCanBeDrawn() throws {
    #expect(try !render(Text("Made up"), name: "smoke").isEmpty)
}

private let families: [(FontFamily, String)] = [(.display, "Syne"), (.body, "IBM Plex Sans")]

@Test(arguments: families)
func bundledFontsAreUsedAtTheirWeights(family: FontFamily, name: String) throws {
    try Theme.registerFonts(in: fontsFolder)
    try Theme.registerFonts(in: fontsFolder)
    let regular = Theme.font(family, size: 40, weight: 400)
    let bold = Theme.font(family, size: 40, weight: 700)
    #expect(regular.familyName == name && bold.familyName == name)
    let width = { (font: NSFont) in ("Measure me" as NSString).size(withAttributes: [.font: font]).width }
    #expect(width(bold) > width(regular))
}
