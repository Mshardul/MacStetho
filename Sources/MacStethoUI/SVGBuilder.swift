import SwiftUI

/// Turns one command after another into a path.
struct SVGBuilder {
    var path = Path()
    private var current = CGPoint.zero
    private var start = CGPoint.zero
    /// The last control points, which S and T mirror.
    private var cubicControl: CGPoint?
    private var quadControl: CGPoint?

    /// Reads one set of numbers for `command`. False when the path is broken there.
    mutating func apply(_ command: Character, _ scanner: inout SVGScanner) -> Bool {
        let origin = command.isLowercase ? current : .zero
        let kind = Character(command.uppercased())
        switch kind {
        case "M", "L", "H", "V": return line(kind, origin, &scanner)
        case "C", "S": return cubic(kind, origin, &scanner)
        case "Q", "T": return quad(kind, origin, &scanner)
        case "A": return arc(origin, &scanner)
        case "Z":
            path.closeSubpath()
            move(to: start)
            return true
        default: return false
        }
    }

    private mutating func move(to point: CGPoint) {
        current = point
        cubicControl = nil
        quadControl = nil
    }

    private mutating func line(_ kind: Character, _ origin: CGPoint, _ scanner: inout SVGScanner) -> Bool {
        var end = current
        switch kind {
        case "H":
            guard let across = scanner.number() else { return false }
            end.x = origin.x + across
        case "V":
            guard let down = scanner.number() else { return false }
            end.y = origin.y + down
        default:
            guard let point = scanner.point(from: origin) else { return false }
            end = point
        }
        if kind == "M" {
            path.move(to: end)
            start = end
        } else {
            path.addLine(to: end)
        }
        move(to: end)
        return true
    }

    private mutating func cubic(_ kind: Character, _ origin: CGPoint, _ scanner: inout SVGScanner) -> Bool {
        let mirrored = mirror(cubicControl)
        guard let first = kind == "S" ? mirrored : scanner.point(from: origin),
            let second = scanner.point(from: origin), let end = scanner.point(from: origin)
        else { return false }
        path.addCurve(to: end, control1: first, control2: second)
        move(to: end)
        cubicControl = second
        return true
    }

    private mutating func quad(_ kind: Character, _ origin: CGPoint, _ scanner: inout SVGScanner) -> Bool {
        let mirrored = mirror(quadControl)
        guard let control = kind == "T" ? mirrored : scanner.point(from: origin),
            let end = scanner.point(from: origin)
        else { return false }
        path.addQuadCurve(to: end, control: control)
        move(to: end)
        quadControl = control
        return true
    }

    private mutating func arc(_ origin: CGPoint, _ scanner: inout SVGScanner) -> Bool {
        guard let radiusX = scanner.number(), let radiusY = scanner.number(), let rotation = scanner.number(),
            let isLarge = scanner.flag(), let isSweeping = scanner.flag(), let end = scanner.point(from: origin)
        else { return false }
        let arc = SVGArc(
            radii: CGSize(width: abs(radiusX), height: abs(radiusY)), rotation: rotation * .pi / 180,
            isLarge: isLarge, isSweeping: isSweeping)
        arc.add(to: &path, from: current, to: end)
        move(to: end)
        return true
    }

    private func mirror(_ control: CGPoint?) -> CGPoint {
        guard let control else { return current }
        return CGPoint(x: 2 * current.x - control.x, y: 2 * current.y - control.y)
    }
}
