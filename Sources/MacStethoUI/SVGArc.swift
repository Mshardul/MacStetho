import SwiftUI

/// An arc given by its two ends, drawn as curves. Follows the drawing format's own conversion rules.
struct SVGArc {
    let radii: CGSize
    let rotation: CGFloat
    let isLarge: Bool
    let isSweeping: Bool

    private struct Ellipse {
        var center: CGPoint
        var radii: CGSize
        var rotation: CGFloat
        var startAngle: CGFloat
        var sweep: CGFloat

        func point(_ angle: CGFloat) -> CGPoint {
            let across = radii.width * cos(angle)
            let down = radii.height * sin(angle)
            return CGPoint(
                x: center.x + across * cos(rotation) - down * sin(rotation),
                y: center.y + across * sin(rotation) + down * cos(rotation))
        }

        func slope(_ angle: CGFloat) -> CGVector {
            let across = -radii.width * sin(angle)
            let down = radii.height * cos(angle)
            return CGVector(
                dx: across * cos(rotation) - down * sin(rotation), dy: across * sin(rotation) + down * cos(rotation))
        }
    }

    func add(to path: inout Path, from start: CGPoint, to end: CGPoint) {
        guard radii.width > 0, radii.height > 0, start != end else {
            path.addLine(to: end)
            return
        }
        let ellipse = ellipse(from: start, to: end)
        let count = max(1, Int((abs(ellipse.sweep) / (.pi / 2)).rounded(.up)))
        let step = ellipse.sweep / CGFloat(count)
        let reach = 4 / 3 * tan(step / 4)
        for index in 0..<count {
            let from = ellipse.startAngle + CGFloat(index) * step
            let first = offset(ellipse.point(from), ellipse.slope(from), reach)
            let second = offset(ellipse.point(from + step), ellipse.slope(from + step), -reach)
            path.addCurve(to: ellipse.point(from + step), control1: first, control2: second)
        }
    }

    private func offset(_ point: CGPoint, _ slope: CGVector, _ scale: CGFloat) -> CGPoint {
        CGPoint(x: point.x + slope.dx * scale, y: point.y + slope.dy * scale)
    }

    /// The ellipse the two ends lie on, with radii grown if they are too small to reach.
    private func ellipse(from start: CGPoint, to end: CGPoint) -> Ellipse {
        let halfX = (start.x - end.x) / 2
        let halfY = (start.y - end.y) / 2
        let turnedX = cos(rotation) * halfX + sin(rotation) * halfY
        let turnedY = -sin(rotation) * halfX + cos(rotation) * halfY
        let excess = max(1, (pow(turnedX / radii.width, 2) + pow(turnedY / radii.height, 2)).squareRoot())
        let radiusX = radii.width * excess
        let radiusY = radii.height * excess
        let spread = radiusX * radiusX * turnedY * turnedY + radiusY * radiusY * turnedX * turnedX
        let size = max(0, (radiusX * radiusX * radiusY * radiusY - spread) / spread).squareRoot()
        let factor = isLarge == isSweeping ? -size : size
        let centerX = factor * radiusX * turnedY / radiusY
        let centerY = -factor * radiusY * turnedX / radiusX
        let startAngle = atan2((turnedY - centerY) / radiusY, (turnedX - centerX) / radiusX)
        var sweep = atan2((-turnedY - centerY) / radiusY, (-turnedX - centerX) / radiusX) - startAngle
        if !isSweeping, sweep > 0 { sweep -= 2 * .pi }
        if isSweeping, sweep < 0 { sweep += 2 * .pi }
        let center = CGPoint(
            x: cos(rotation) * centerX - sin(rotation) * centerY + (start.x + end.x) / 2,
            y: sin(rotation) * centerX + cos(rotation) * centerY + (start.y + end.y) / 2)
        return Ellipse(
            center: center, radii: CGSize(width: radiusX, height: radiusY), rotation: rotation,
            startAngle: startAngle, sweep: sweep)
    }
}
