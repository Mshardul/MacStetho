import SwiftUI

/// A four-pointed star, for the eyes and the sparks.
private func star(_ centerX: CGFloat, _ centerY: CGFloat, _ radius: CGFloat) -> String {
    let top = "\(centerX) \(centerY - radius)"
    let middle = "\(centerX) \(centerY)"
    let right = "\(centerX + radius) \(centerY)"
    let bottom = "\(centerX) \(centerY + radius)"
    let left = "\(centerX - radius) \(centerY)"
    return "M\(top)Q\(middle) \(right)Q\(middle) \(bottom)Q\(middle) \(left)Q\(middle) \(top)z"
}

extension Doctor {
    func face(_ painter: Painter) {
        switch mood {
        case .attentive: attentiveEyes(painter)
        case .overjoyed: starryEyes(painter)
        case .content: contentEyes(painter)
        case .puzzled: puzzledEyes(painter)
        case .worried: pleadingEyes(painter, radius: 13.5)
        case .pleading: pleadingEyes(painter, radius: 17)
        }
    }

    private func round(_ painter: Painter, _ eyeX: CGFloat, radius: CGFloat = 12) {
        painter.circle(eyeX, 98, radius, DoctorPaint.ink)
        painter.circle(eyeX + 4, 93, radius * 0.37, DoctorPaint.glint)
        painter.circle(eyeX - 4, 103, radius * 0.17, DoctorPaint.glint)
    }

    private func contentEyes(_ painter: Painter) {
        painter.draw("M64 78q12-8 22-2M136 78q-12-8-22-2", DoctorPaint.brow)
        round(painter, 76)
        round(painter, 124)
    }

    private func attentiveEyes(_ painter: Painter) {
        painter.draw("M62 74q13-5 26 0M138 74q-13-5-26 0", DoctorPaint.brow)
        for eyeX in [CGFloat(76), 124] {
            painter.circle(eyeX, 98, 13, DoctorPaint.ink)
            painter.circle(eyeX + 4, 93, 4.5, DoctorPaint.glint)
        }
        painter.circle(76, 98, 21, DoctorPaint.glass)
        painter.circle(124, 98, 21, DoctorPaint.glass)
        painter.draw("M97 95q3-4 6 0M55 94l-10-5M145 94l10-5", DoctorPaint.glass)
    }

    private func starryEyes(_ painter: Painter) {
        painter.draw("M62 76q14-10 26-3M138 76q-14-10-26-3", DoctorPaint.brow)
        for eyeX in [CGFloat(75), 125] {
            painter.circle(eyeX, 97, 15, DoctorPaint.ink)
            painter.draw(star(eyeX + 3, 93, 10), DoctorPaint.glint)
            painter.circle(eyeX - 6, 104, 3, DoctorPaint.glint)
        }
    }

    private func puzzledEyes(_ painter: Painter) {
        painter.draw("M62 84q12-4 24 0M138 73q-12-10-26-1", DoctorPaint.brow)
        round(painter, 76, radius: 10.5)
        round(painter, 124, radius: 14)
    }

    private func pleadingEyes(_ painter: Painter, radius: CGFloat) {
        painter.draw("M58 80q14 0 28-12M142 80q-14 0-28-12", DoctorPaint.brow)
        for eyeX in [CGFloat(75), 125] {
            painter.ellipse(eyeX, 97, CGSize(width: radius, height: radius + 1.5), DoctorPaint.ink)
            painter.circle(eyeX + radius * 0.3, 97 - radius * 0.4, radius * 0.42, DoctorPaint.glint)
            painter.circle(eyeX - radius * 0.42, 97 + radius * 0.2, radius * 0.2, DoctorPaint.glint)
            let rim = "M\(eyeX - radius * 0.7) \(97 + radius * 0.62)q\(radius * 0.7) \(radius * 0.55) \(radius * 1.4) 0"
            painter.draw(rim, DoctorPaint.water)
        }
    }

    func mouth(_ painter: Painter) {
        switch mood {
        case .attentive:
            painter.draw("M100 122v9M91 133q9 3 18 0", DoctorPaint.seam)
        case .overjoyed:
            painter.draw("M80 130q20 7 40 0-2 28-20 28t-20-28z", DoctorPaint.ink)
            painter.draw("M88 145q12-8 24 0-3 12-12 12t-12-12z", DoctorPaint.tongue)
            painter.draw("M100 122v11", DoctorPaint.seam)
        case .content:
            painter.draw("M88 131q12 6 24 0 0 17-12 17t-12-17z", DoctorPaint.tongue)
            painter.draw("M100 122v9", DoctorPaint.seam)
        case .puzzled:
            painter.draw("M100 122v7", DoctorPaint.seam)
            painter.ellipse(100, 136, CGSize(width: 5, height: 6), DoctorPaint.ink)
        case .worried, .pleading:
            painter.draw("M100 122v7M92 137q8-8 16 0", DoctorPaint.seam)
        }
    }

    /// What floats around the head: sparks when overjoyed, a question mark when puzzled.
    func sparks(_ painter: Painter) {
        if mood == .overjoyed {
            painter.draw(star(24, 40, 14) + star(178, 30, 11) + star(186, 70, 7), DoctorPaint.spark)
        }
        if mood == .puzzled {
            let mark = Text("?")
                .font(Font(Theme.font(.display, size: 46, weight: 800) as CTFont))
                .foregroundStyle(Theme.Palette.warn)
            painter.context.draw(mark, at: CGPoint(x: 160, y: 54), anchor: .bottomLeading)
        }
    }
}
