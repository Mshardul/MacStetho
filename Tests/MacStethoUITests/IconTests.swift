import AppKit
import ImageIO
import MacStethoScreens
import MacStethoUI
import SwiftUI
import Testing
import UniformTypeIdentifiers

/// The doctor on a rounded square, designed at 1024 points and scaled to `side`.
@MainActor
private func icon(side: CGFloat) -> some View {
    let backdrop = [Theme.Palette.bgLit, Theme.Palette.bgDeep]
    return ZStack {
        RoundedRectangle(cornerRadius: 185, style: .continuous)
            .fill(LinearGradient(colors: backdrop, startPoint: .top, endPoint: .bottom))
            .frame(width: 824, height: 824)
        DoctorView(mood: .content, size: 700)
    }
    .frame(width: 1024, height: 1024)
    .scaleEffect(side / 1024)
    .frame(width: side, height: side)
}

/// Writes the icon the bundle script copies. Copy it to `Resources/AppIcon.icns` after changing the doctor.
@MainActor @Test func theAppIconHoldsEverySize() throws {
    let images = try [16, 32, 128, 256, 512, 1024].map { side in
        let png = try render(icon(side: CGFloat(side)), name: "icon-\(side)", scale: 1)
        let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }
    let file = screensFolder.appending(path: "AppIcon.icns")
    let type = UTType.icns.identifier as CFString
    let destination = try #require(CGImageDestinationCreateWithURL(file as CFURL, type, images.count, nil))
    for image in images {
        // The format files 1024 pixels as 512 points at twice the density, and drops it otherwise.
        let density = image.width == 1024 ? 144 : 72
        let properties = [kCGImagePropertyDPIWidth: density, kCGImagePropertyDPIHeight: density] as CFDictionary
        CGImageDestinationAddImage(destination, image, properties)
    }
    #expect(CGImageDestinationFinalize(destination))
    let written = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
    let found = (0..<CGImageSourceGetCount(written)).compactMap {
        CGImageSourceCreateImageAtIndex(written, $0, nil)?.width
    }
    #expect(found.sorted() == [16, 32, 128, 256, 512, 1024])
}
