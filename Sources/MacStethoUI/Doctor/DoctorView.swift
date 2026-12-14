import MacStethoScreens
import SwiftUI

/// The Shih Tzu doctor, drawn from the shapes of the mockups' `doctor.js`.
public struct DoctorView: View {
    private let mood: Mood
    private let size: CGFloat

    /// The doctor with one of its faces, `size` points square.
    public init(mood: Mood, size: CGFloat) {
        self.mood = mood
        self.size = size
    }

    /// The drawing.
    public var body: some View {
        Canvas { context, _ in
            var scaled = context
            let scale = size / 212
            scaled.translateBy(x: 0, y: (size - 210 * scale) / 2)
            scaled.scaleBy(x: scale, y: scale)
            scaled.translateBy(x: 6, y: 4)
            Doctor(mood: mood).paint(Painter(context: scaled))
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.45), radius: 6, y: 8)
        .accessibilityElement()
        .accessibilityLabel("Doctor looking \(mood.rawValue)")
    }
}

/// What the doctor looks like in one mood.
struct Doctor {
    let mood: Mood

    var isHappy: Bool {
        mood == .content || mood == .overjoyed || mood == .attentive
    }

    private var tilt: Double {
        if mood == .puzzled { return -13 }
        return isHappy ? 0 : -7
    }

    func paint(_ painter: Painter) {
        coat(painter)
        let head = painter.turned(tilt, around: CGPoint(x: 100, y: 130))
        self.head(head)
        face(head)
        muzzle(head.moved(y: isHappy ? 0 : 6))
        sparks(painter)
    }
}
