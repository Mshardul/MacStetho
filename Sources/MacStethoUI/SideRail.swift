import MacStethoScreens
import SwiftUI

extension Page {
    /// The icon's drawing from the mockups' `basics.js`, in a 24 point box.
    var iconPath: String {
        switch self {
        case .scan: "M3 12h4l2.5-6 5 12 2.5-6h4"
        case .treat: "M7 3h10v18H7zM10 8h4M10 12h4M10 16h2"
        case .processor: "M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4"
        case .memory: "M3 7h18v10H3zM7 11v2M12 11v2M17 11v2"
        case .processes: "M4 6h16M4 12h16M4 18h10M18 16l2 2-2 2"
        case .disk: "M4 6c0-4 16-4 16 0s-16 4-16 0v12c0 4 16 4 16 0V6"
        case .battery: "M3 8h15v8H3zM21 11v2"
        case .network: "M8 5v14M4 9l4-4 4 4M16 19V5M12 15l4 4 4-4"
        case .apps: "M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"
        case .startup: "M12 3v9M7 7a8 8 0 1 0 10 0"
        case .record: "M12 4a8 8 0 1 1-8 8M4 4v5h5M12 8v4l3 2"
        case .about: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 11v5.5M12 7.5v.5"
        case .settings: "M4 7h9M17 7h3M4 17h3M11 17h9M15 4v6M9 14v6"
        }
    }
}

/// The pages down the left side: checking up, hardware, software, and the app's own at the bottom.
struct SideRail: View {
    let selected: Page
    let select: (Page) -> Void

    private static let top: [[Page]] = [
        [.scan, .treat], [.processor, .memory, .processes, .disk, .battery, .network], [.apps, .startup],
    ]

    var body: some View {
        VStack(spacing: 2) {
            ForEach(Self.top, id: \.self) { group in
                if group != Self.top.first { divider }
                ForEach(group, id: \.self) { item($0) }
            }
            Spacer(minLength: 0)
            ForEach([Page.record, .settings, .about], id: \.self) { item($0) }
        }
        // The window buttons sit over the top of the rail.
        .padding(.top, 40)
        .padding(.bottom, Theme.Space.medium)
        .frame(width: 84)
        .overlay(alignment: .trailing) { Theme.Palette.lineSoft.frame(width: 1) }
    }

    private var divider: some View {
        Theme.Palette.line.frame(width: 44, height: 1).padding(.vertical, Theme.Space.xsmall)
    }

    private func item(_ page: Page) -> some View {
        let isOn = page == selected
        return Button {
            select(page)
        } label: {
            VStack(spacing: 2) {
                icon(page)
                Text(page.name).type(.body, 11, isOn ? 600 : 400)
            }
            .foregroundStyle(isOn ? Theme.Palette.textOnLight : Theme.Palette.textMute)
            .padding(.top, 6)
            .padding(.bottom, 4)
            .frame(width: 68)
            .background(isOn ? Theme.Palette.text : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.medium))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func icon(_ page: Page) -> some View {
        Path(svg: page.iconPath)
            .applying(CGAffineTransform(scaleX: 20.0 / 24, y: 20.0 / 24))
            .stroke(style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}
