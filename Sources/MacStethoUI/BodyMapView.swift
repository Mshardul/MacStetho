import MacStethoScreens
import SwiftUI

/// The inside of the Mac, with each area drawn for its health.
public struct BodyMapView: View {
    private let parts: [MapPart]
    private let chip: String?
    private let allowAccess: () -> Void

    /// The picture for `parts`. `chip` is written on the processor.
    public init(parts: [MapPart], chip: String?, allowAccess: @escaping () -> Void = {}) {
        self.parts = parts
        self.chip = chip
        self.allowAccess = allowAccess
    }

    /// The drawing, with the permission button on the area that needs it.
    public var body: some View {
        Canvas { context, _ in
            // The view box is 90 120 1030 320, centred in 340 points of height.
            let painter = Painter(context: context).moved(x: -90, y: -110)
            drawShell(painter)
            for part in parts { draw(part, painter) }
        }
        .frame(width: 1030, height: 340)
        .shadow(color: Color(hex: 0x82C8FF, opacity: 0.4), radius: 4)
        .accessibilityChildren {
            ForEach(parts, id: \.area) { part in Text(description(of: part)) }
        }
        .overlay(alignment: .topLeading) { accessButton }
    }

    @ViewBuilder private var accessButton: some View {
        if let part = parts.first(where: \.offersAccess), let shape = MapShape.of(part.area) {
            Button {
                allowAccess()
            } label: {
                Text("Allow access")
                    .type(.body, 13, 600)
                    .foregroundStyle(Theme.Palette.textOnLight)
                    .frame(width: 104, height: 28)
                    .background(Theme.Palette.warn, in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            .offset(x: shape.callout.x - 90, y: shape.callout.y + 50 - 110)
        }
    }

    private func description(of part: MapPart) -> String {
        [MapShape.of(part.area)?.name ?? "", part.value, part.state.label]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    private func drawShell(_ painter: Painter) {
        let detail = Paint(stroke: Theme.Palette.scan.opacity(0.55), width: 1.4)
        painter.rect(
            CGRect(x: 308, y: 132, width: 564, height: 292), corner: 28,
            Paint(stroke: Theme.Palette.scan, width: 2))
        painter.rect(CGRect(x: 326, y: 152, width: 100, height: 168), corner: 14, detail)
        for fanY in [CGFloat(194), 276] {
            painter.circle(376, fanY, 32, detail)
            painter.circle(376, fanY, 9, detail)
        }
        painter.rect(CGRect(x: 796, y: 152, width: 58, height: 168), corner: 12, detail)
    }

    private func draw(_ part: MapPart, _ painter: Painter) {
        guard let shape = MapShape.of(part.area) else { return }
        var faded = painter
        faded.context.opacity = part.state.opacity
        for block in shape.blocks { faded.rect(block, corner: shape.corner, part.state.blockPaint) }
        if part.area == .processor, let chip {
            let name = chip.replacingOccurrences(of: "Apple ", with: "")
            let style = TextStyle(family: .display, size: 22, weight: 700, color: Theme.Palette.text)
            faded.write(name, style, at: CGPoint(x: 529, y: 200), align: 0.5)
        }
        faded.draw(shape.lead, part.state.leadPaint)
        callout(part, shape, faded)
    }

    private func callout(_ part: MapPart, _ shape: MapShape, _ painter: Painter) {
        let align: CGFloat = shape.endsAtCallout ? 1 : 0
        let textX = shape.callout.x
        let textY = shape.callout.y
        let name = TextStyle(family: .display, size: 19, weight: 700, color: Theme.Palette.textBright)
        let value = TextStyle(family: .body, size: 13, weight: 400, color: Theme.Palette.textMute)
        let state = TextStyle(family: .body, size: 12.5, weight: 600, color: part.state.color)
        painter.write(shape.name, name, at: CGPoint(x: textX, y: textY), align: align)
        painter.write(part.value, value, at: CGPoint(x: textX, y: textY + 19), align: align)
        painter.write(part.state.label, state, at: CGPoint(x: textX, y: textY + 38), align: align)
    }
}
