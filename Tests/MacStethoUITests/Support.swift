import AppKit
import MacStethoUI
import SwiftUI
import Testing

let repositoryRoot = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

let fontsFolder = repositoryRoot.appending(path: "Resources/Fonts")

let screensFolder = repositoryRoot.appending(path: ".build/screens")

/// Draws a view from made-up data to `.build/screens` and returns the PNG.
@MainActor
func render(_ view: some View, name: String, scale: CGFloat = 2) throws -> Data {
    // Only the font test needs the fonts; without them the drawing uses system fonts.
    try? Theme.registerFonts(in: fontsFolder)
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    let image = try #require(renderer.cgImage)
    let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    try FileManager.default.createDirectory(at: screensFolder, withIntermediateDirectories: true)
    try png.write(to: screensFolder.appending(path: "\(name).png"))
    return png
}
