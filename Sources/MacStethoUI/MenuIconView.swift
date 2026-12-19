import MacStethoScreens
import SwiftUI

/// The small front-facing dog of the menu bar, drawn from the shapes of the mockups' `menubar.js` on a 64 by 52 grid.
/// A dot shows only when something is wrong or could not be checked. The grey version keeps the dot's colour.
public struct MenuIconView: View {
    private let mood: Mood
    private let isGrey: Bool
    private let size: CGFloat

    /// The icon for a face, `size` points high.
    public init(mood: Mood, isGrey: Bool = false, size: CGFloat = 22) {
        self.mood = mood
        self.isGrey = isGrey
        self.size = size
    }

    /// The drawing.
    public var body: some View {
        Canvas { context, _ in
            var scaled = context
            scaled.scaleBy(x: size / 58, y: size / 58)
            scaled.translateBy(x: -1, y: 2)
            MenuDog(isGrey: isGrey, dot: dotColor).paint(Painter(context: scaled))
        }
        .frame(width: size * 62 / 58, height: size)
        .accessibilityElement()
        .accessibilityLabel("MacStetho, \(mood.rawValue)")
    }

    private var dotColor: Color? {
        switch mood {
        case .worried: Theme.Palette.warn
        case .pleading: Theme.Palette.bad
        case .puzzled: Theme.Palette.unknown
        default: nil
        }
    }
}

/// The shapes of the small dog.
private struct MenuDog {
    static let ear = "M22 9C13 8 9 18 9 28C9 33 6 36 9 39C11 39 12 38 13 36C13 40 16 42 19 40C22 36 24 18 22 9Z"
    static let body = "M19 30C13 34 11 44 13 49Q16 52 20 50Q23 53 27 50H37Q41 53 44 50Q48 52 51 49C53 44 51 34 45 30Z"
    static let head =
        "M32 7C43 7 48 15 48 23C48 28 46 31 49 33C45 36 41 34 40 33C38 37 34 38 32 36C30 38 26 37 24 33"
        + "C23 34 19 36 15 33C18 31 16 28 16 23C16 15 21 7 32 7Z"
    static let knot = "M28 9C24 6 24 2 28 2C29 -1 35 -1 36 2C40 2 40 6 36 9Z"
    static let bow = "M32 9C29 5 23 4 23 8C23 12 25 14 32 11C39 14 41 12 41 8C41 4 35 5 32 9Z"
    static let tube = [
        "M20 34C18 48 28 49 32 49C38 49 40 45 42 40", "M44 34C45 37 44 39 42 40", "M42 40C45 40 45 42 45 44",
    ]

    let isGrey: Bool
    let dot: Color?

    func paint(_ painter: Painter) {
        let ink = Theme.Dog.ink
        let mint = isGrey ? Theme.Dog.greyMint : Theme.Dog.mint
        let fur = Paint(fill: isGrey ? Theme.Dog.greyFur : Theme.Dog.fur, stroke: ink, width: 1.7)
        let coat = Paint(fill: Theme.Dog.coat, stroke: ink, width: 1.7)
        let line = Paint(stroke: ink, width: 1.6)
        painter.draw(Self.body, coat)
        painter.draw("M26 43v8M38 43v8", line)
        painter.draw(Self.head, coat)
        painter.draw(Self.ear, fur)
        painter.mirrored(width: 64).draw(Self.ear, fur)
        painter.draw(Self.knot, coat)
        painter.draw(Self.bow, Paint(fill: mint, stroke: ink, width: 1.6))
        for centre in [25.5, 38.5] {
            painter.circle(centre, 22, 3.4, Paint(fill: ink))
            painter.circle(centre - 1.2, 20.8, 1.2, Paint(fill: Theme.Dog.glint))
        }
        painter.ellipse(32, 28, CGSize(width: 3.6, height: 2.7), Paint(fill: ink))
        painter.draw("M32 30v2M26 33.5q3 1 6-1.5q3 2.5 6 1.5", line)
        for path in Self.tube { painter.draw(path, Paint(stroke: ink, width: 6)) }
        for path in Self.tube { painter.draw(path, Paint(stroke: mint, width: 3)) }
        let disc = Paint(fill: mint, stroke: ink, width: 1.8)
        painter.circle(45, 45, 5, disc)
        painter.circle(45, 45, 2.2, Paint(fill: Theme.Dog.glint))
        painter.circle(32, 49, 2, disc)
        if let dot { painter.circle(9, 48, 7, Paint(fill: dot, stroke: ink, width: 2.5)) }
    }
}
