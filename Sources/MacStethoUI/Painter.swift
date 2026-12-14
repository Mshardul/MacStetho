import SwiftUI

/// How a shape is filled and outlined, like a class in the mockups' style sheets.
struct Paint {
    var fill: Color?
    var stroke: Color?
    var width: CGFloat = 1
    var dash: [CGFloat] = []
}

/// The type of a piece of text in a drawing.
struct TextStyle {
    var family: FontFamily
    var size: CGFloat
    var weight: Int
    var color: Color
}

/// Draws shapes written as in the mockups.
struct Painter {
    var context: GraphicsContext

    func draw(_ path: Path, _ paint: Paint) {
        if let fill = paint.fill { context.fill(path, with: .color(fill)) }
        if let stroke = paint.stroke {
            let style = StrokeStyle(lineWidth: paint.width, lineCap: .round, lineJoin: .round, dash: paint.dash)
            context.stroke(path, with: .color(stroke), style: style)
        }
    }

    func draw(_ svg: String, _ paint: Paint) {
        draw(Path(svg: svg), paint)
    }

    func circle(_ centerX: CGFloat, _ centerY: CGFloat, _ radius: CGFloat, _ paint: Paint) {
        ellipse(centerX, centerY, CGSize(width: radius, height: radius), paint)
    }

    func ellipse(_ centerX: CGFloat, _ centerY: CGFloat, _ radii: CGSize, _ paint: Paint) {
        let origin = CGPoint(x: centerX - radii.width, y: centerY - radii.height)
        let box = CGRect(origin: origin, size: CGSize(width: radii.width * 2, height: radii.height * 2))
        draw(Path(ellipseIn: box), paint)
    }

    func rect(_ rect: CGRect, corner: CGFloat, _ paint: Paint) {
        draw(Path(roundedRect: rect, cornerRadius: corner), paint)
    }

    /// Writes on a baseline. `align` is 0 to start at the point, 0.5 to centre on it and 1 to end at it.
    func write(_ text: String, _ style: TextStyle, at point: CGPoint, align: CGFloat = 0) {
        let font = Font(Theme.font(style.family, size: style.size, weight: style.weight) as CTFont)
        let resolved = context.resolve(Text(text).font(font).foregroundStyle(style.color))
        let size = resolved.measure(in: CGSize(width: 1000, height: 200))
        let origin = CGPoint(x: point.x - size.width * align, y: point.y - resolved.firstBaseline(in: size))
        context.draw(resolved, in: CGRect(origin: origin, size: size))
    }

    /// A copy turned by `degrees` around a point.
    func turned(_ degrees: Double, around point: CGPoint) -> Painter {
        var copy = self
        copy.context.translateBy(x: point.x, y: point.y)
        copy.context.rotate(by: .degrees(degrees))
        copy.context.translateBy(x: -point.x, y: -point.y)
        return copy
    }

    /// A copy moved by an offset.
    func moved(x across: CGFloat = 0, y down: CGFloat = 0) -> Painter {
        var copy = self
        copy.context.translateBy(x: across, y: down)
        return copy
    }

    /// A copy mirrored left to right within a drawing `width` wide.
    func mirrored(width: CGFloat) -> Painter {
        var copy = moved(x: width)
        copy.context.scaleBy(x: -1, y: 1)
        return copy
    }
}
