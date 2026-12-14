import MacStethoCore
import MacStethoScreens
import SwiftUI

/// Where one area sits on the picture, in the coordinates of the mockup's `bodymap.js`.
struct MapShape {
    let name: String
    let blocks: [CGRect]
    let corner: CGFloat
    let lead: String
    let callout: CGPoint
    /// Whether the words end at the callout point instead of starting there.
    let endsAtCallout: Bool

    static func of(_ area: Area) -> MapShape? {
        switch area {
        case .processor: processor
        case .memory: memory
        case .disk: disk
        case .battery: battery
        case .network, .apps, .startup: nil
        }
    }

    private static let processor = MapShape(
        name: "Processor", blocks: [CGRect(x: 444, y: 154, width: 170, height: 76)], corner: 10,
        lead: "M300 180h144", callout: CGPoint(x: 290, y: 176), endsAtCallout: true)

    private static let memory = MapShape(
        name: "Memory", blocks: (0..<4).map { CGRect(x: 444 + $0 * 44, y: 246, width: 34, height: 48) },
        corner: 4, lead: "M300 330h132l20-36", callout: CGPoint(x: 290, y: 326), endsAtCallout: true)

    private static let disk = MapShape(
        name: "Disk",
        blocks: (0..<8).map { CGRect(x: 650 + ($0 % 4) * 36, y: 238 + ($0 / 4) * 36, width: 30, height: 30) },
        corner: 4, lead: "M880 196h-60l-34 42", callout: CGPoint(x: 890, y: 192), endsAtCallout: false)

    private static let battery = MapShape(
        name: "Battery", blocks: (0..<4).map { CGRect(x: 326 + $0 * 134, y: 340, width: 122, height: 66) },
        corner: 10, lead: "M880 372h-18", callout: CGPoint(x: 890, y: 368), endsAtCallout: false)
}

extension PartState {
    var color: Color {
        switch self {
        case .healthy: Theme.Palette.healthy
        case .strained: Theme.Palette.warn
        case .critical: Theme.Palette.bad
        case .couldNotCheck, .notBuilt, .switchedOff, .ignored: Theme.Palette.unknown
        }
    }

    private var dash: [CGFloat] {
        self == .couldNotCheck ? [5, 5] : []
    }

    private var fill: Color? {
        switch self {
        case .healthy, .ignored: color.opacity(0.16)
        case .strained, .critical: color.opacity(0.85)
        case .couldNotCheck, .notBuilt, .switchedOff: nil
        }
    }

    var opacity: Double {
        self == .notBuilt || self == .switchedOff ? 0.55 : 1
    }

    var blockPaint: Paint {
        Paint(fill: fill, stroke: color, width: 1.4, dash: dash)
    }

    var leadPaint: Paint {
        Paint(stroke: color, width: 1.4, dash: dash)
    }
}
