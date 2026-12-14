import SwiftUI

/// The doctor's paints, named after the classes of `doctor.css`.
enum DoctorPaint {
    static let coat = Paint(fill: Theme.Dog.coat, stroke: Theme.Dog.ink, width: 3)
    static let fur = Paint(fill: Theme.Dog.fur, stroke: Theme.Dog.ink, width: 3)
    static let patch = Paint(fill: Theme.Dog.fur)
    static let shade = Paint(stroke: Theme.Dog.furShade, width: 3)
    static let shirt = Paint(fill: Theme.Dog.shirt, stroke: Theme.Dog.ink, width: 3)
    static let seam = Paint(stroke: Theme.Dog.ink, width: 3)
    static let tube = Paint(stroke: Theme.Dog.mint, width: 5)
    static let chest = Paint(fill: Theme.Dog.metal, stroke: Theme.Dog.mint, width: 4)
    static let bow = Paint(fill: Theme.Dog.mint, stroke: Theme.Dog.ink, width: 3)
    static let brow = Paint(stroke: Theme.Dog.coat, width: 5.5)
    static let ink = Paint(fill: Theme.Dog.ink)
    static let glint = Paint(fill: Theme.Dog.glint)
    static let water = Paint(stroke: Theme.Dog.water, width: 3)
    static let spark = Paint(fill: Theme.Palette.warn)
    static let tongue = Paint(fill: Theme.Dog.tongue, stroke: Theme.Dog.ink, width: 3)
    static let glass = Paint(stroke: Theme.Dog.mint, width: 4)
}

private enum DoctorShape {
    static let ear =
        "M64 56C36 52 24 82 22 112c-2 18-10 28-4 40 6 0 8-4 10-8 0 10 2 18 10 22 4-6 5-10 6-14 4 8 10 10 16 8 "
        + "2-6 1-10 0-14 8-4 12-16 14-30 4-28 2-48-10-60z"
    static let earShade = "M42 84c-8 20-6 44-12 62M58 80c-2 24-4 44-10 68"
    static let head =
        "M100 40c36 0 56 24 56 60 0 14-2 24-6 32 6 2 8 6 8 8-6 2-12 1-16-2-4 8-10 12-16 12 0 4 1 8 3 10-8 0-14-3-17-6"
        + "-8 4-16 4-24 0-3 3-9 6-17 6 2-2 3-6 3-10-6 0-12-4-16-12-4 3-10 4-16 2 0-2 2-6 8-8-4-8-6-18-6-32 "
        + "0-36 20-60 56-60z"
    static let patches =
        "M92 46C64 50 46 70 48 100c2 18 16 26 30 19s14-26 14-42z"
        + "M108 46c28 4 46 24 44 54-2 18-16 26-30 19s-14-26-14-42z"
    static let tuft = "M84 46c-6-18 2-32 12-38 0 8 2 12 6 14 2-8 8-14 16-14-4 6-5 10-4 14 6 2 10 10 2 24"
    static let bow = "M100 42L80 32c-4 6-4 16 0 20zM100 42l20-10c4 6 4 16 0 20z"
    static let muzzle =
        "M100 108c-12 0-20 8-26 14-10 8-22 8-34 6 6 8 14 12 22 12-4 4-8 6-14 6 10 8 28 8 40-2 4 4 8 6 12 6s8-2 12-6"
        + "c12 10 30 10 40 2-6 0-10-2-14-6 8 0 16-4 22-12-12 2-24 2-34-6-6-6-14-14-26-14z"
}

extension Doctor {
    func coat(_ painter: Painter) {
        painter.draw("M44 204c2-34 22-50 56-50s54 16 56 50z", DoctorPaint.coat)
        painter.draw("M78 156l22 30 22-30", DoctorPaint.shirt)
        painter.draw("M78 156l-8 22 18-2 12 28M122 156l8 22-18-2-12 28", DoctorPaint.seam)
        painter.draw("M70 158c-6 28 6 40 18 40s18-10 16-24M130 158c6 14 8 22 4 30", DoctorPaint.tube)
        painter.circle(134, 192, 9, DoctorPaint.chest)
    }

    private var droop: Double {
        switch mood {
        case .attentive: 13
        case .overjoyed: 7
        case .content: 0
        case .worried, .pleading, .puzzled: 5
        }
    }

    func head(_ painter: Painter) {
        ears(painter)
        ears(painter.mirrored(width: 200))
        painter.draw(DoctorShape.head, DoctorPaint.coat)
        painter.draw(DoctorShape.patches, DoctorPaint.patch)
        painter.draw(DoctorShape.tuft, DoctorPaint.coat)
        painter.draw(DoctorShape.bow, DoctorPaint.bow)
        painter.circle(100, 42, 6, DoctorPaint.bow)
    }

    private func ears(_ painter: Painter) {
        let ear = painter.turned(droop, around: CGPoint(x: 64, y: 60))
        ear.draw(DoctorShape.ear, DoctorPaint.fur)
        ear.draw(DoctorShape.earShade, DoctorPaint.shade)
    }

    func muzzle(_ painter: Painter) {
        painter.draw(DoctorShape.muzzle, DoctorPaint.coat)
        painter.draw("M90 112c0-6 20-6 20 0 0 6-6 10-10 10s-10-4-10-10z", DoctorPaint.ink)
        painter.circle(95, 111, 2, DoctorPaint.glint)
        mouth(painter)
    }
}
