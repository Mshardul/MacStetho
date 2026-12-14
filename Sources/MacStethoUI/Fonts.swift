import AppKit
import CoreText
import SwiftUI

/// The two typefaces: one for headings, one for everything else.
public enum FontFamily: Sendable {
    case display, body

    var name: String {
        self == .display ? "Syne" : "IBM Plex Sans"
    }
}

extension Theme {
    /// The "wght" axis of a variable font.
    private static let weightAxis = 0x7767_6874

    /// One of the bundled typefaces at a size and weight, or the system font if it is missing.
    public static func font(_ family: FontFamily, size: CGFloat, weight: Int) -> NSFont {
        let descriptor = NSFontDescriptor(fontAttributes: [
            .family: family.name,
            .variation: [NSNumber(value: weightAxis): NSNumber(value: weight)],
        ])
        let fallback = NSFont.systemFont(ofSize: size, weight: weight >= 600 ? .bold : .regular)
        return NSFont(descriptor: descriptor, size: size) ?? fallback
    }

    /// Makes the fonts in `folder` usable by this process. The app's bundle does this by itself.
    public static func registerFonts(in folder: URL) throws {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "ttf" {
            var failure: Unmanaged<CFError>?
            if CTFontManagerRegisterFontsForURL(file as CFURL, .process, &failure) { continue }
            guard let error = failure?.takeRetainedValue() else { continue }
            let code = CFErrorGetCode(error)
            let known = [CTFontManagerError.alreadyRegistered.rawValue, CTFontManagerError.duplicatedName.rawValue]
            if !known.contains(code) { throw error }
        }
    }
}

extension View {
    /// Sets one of the bundled typefaces.
    func type(_ family: FontFamily, _ size: CGFloat, _ weight: Int = 400) -> some View {
        font(Font(Theme.font(family, size: size, weight: weight) as CTFont))
    }
}
