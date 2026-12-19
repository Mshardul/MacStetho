import AppKit
import MacStethoScreens
import MacStethoUI
import SwiftUI

/// The doctor's picture for a notification, drawn from the same shapes as everywhere else.
@MainActor
enum AlertPicture {
    /// A PNG of the doctor with this face in a new temporary file, or nil if it could not be made. macOS takes
    /// the file over when it shows the notification.
    static func file(moodName: String) -> URL? {
        let mood = Mood(rawValue: moodName) ?? .worried
        let renderer = ImageRenderer(content: DoctorView(mood: mood, size: 128))
        renderer.scale = 2
        guard let image = renderer.cgImage,
            let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "doctor-\(UUID().uuidString).png")
        return (try? data.write(to: url)) == nil ? nil : url
    }
}
