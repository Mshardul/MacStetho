import MacStethoScreens
import SwiftUI

/// The panel under the menu bar icon. It only reports: its four actions are the same in every state.
public struct MenuPanelView: View {
    private let content: MenuPanelContent
    private let send: (Command) -> Void

    /// The panel showing `content`. Opening the window, running a checkup, Settings and Quit go to `send`.
    public init(content: MenuPanelContent, send: @escaping (Command) -> Void) {
        self.content = content
        self.send = send
    }

    /// The panel.
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            rows.padding(.top, Theme.Space.medium)
            if content.progress != nil || content.note != nil { note.padding(.top, Theme.Space.medium) }
            actions.padding(.top, Theme.Space.large)
            links.padding(.top, Theme.Space.small)
        }
        .padding(Theme.Space.large)
        .frame(width: 340)
        .background {
            EllipticalGradient(
                colors: [Theme.Palette.bgLit, Theme.Palette.bgDeep], center: UnitPoint(x: 0.5, y: 0),
                startRadiusFraction: 0, endRadiusFraction: 0.9)
        }
        .foregroundStyle(Theme.Palette.text)
        .preferredColorScheme(.dark)
    }

    private var head: some View {
        HStack(spacing: Theme.Space.medium) {
            DoctorView(mood: content.mood, size: 84)
            VStack(alignment: .leading, spacing: 2) {
                Text(content.title).type(.display, 17, 700).foregroundStyle(Theme.Palette.textBright)
                Text(content.text).type(.body, 12.5).foregroundStyle(Theme.Palette.textMute)
            }
        }
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(content.rows, id: \.name) { row in
                HStack(spacing: Theme.Space.medium) {
                    dot(row.state)
                    Text(row.name).frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.value).type(.body, 13, 600)
                }
                .type(.body, 13)
                .frame(height: 36)
                .overlay(alignment: .top) { Rectangle().fill(Theme.Palette.lineSoft).frame(height: 1) }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func dot(_ state: MenuPanelContent.RowState) -> some View {
        let colour: Color? =
            switch state {
            case .fine: Theme.Palette.healthy
            case .warn: Theme.Palette.warn
            case .bad: Theme.Palette.bad
            case .unknown: Theme.Palette.unknown
            case .none: nil
            }
        return Circle()
            .fill(colour ?? .clear)
            .overlay { Circle().strokeBorder(colour ?? Theme.Palette.line, lineWidth: 1.5) }
            .frame(width: 10, height: 10)
    }

    @ViewBuilder private var note: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
            if let progress = content.progress {
                Text("Checking your Mac").type(.body, 13, 600).foregroundStyle(Theme.Palette.textBright)
                ProgressBar(progress: progress, width: 290)
            } else if let note = content.note {
                Text(note.headline).type(.body, 13, 600).foregroundStyle(Theme.Palette.textBright)
                if !note.detail.isEmpty {
                    Text(note.detail).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.medium)
        .background(Theme.Palette.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.medium))
    }

    private var actions: some View {
        HStack(spacing: Theme.Space.medium) {
            Button("Open MacStetho") { send(.select(.scan)) }
                .buttonStyle(StethoButtonStyle(sidePadding: 8))
                .frame(maxWidth: .infinity)
            Button("Run checkup") { send(.start) }
                .buttonStyle(StethoButtonStyle(isFilled: false, sidePadding: 8))
                .disabled(!content.canRunCheckup)
                .frame(maxWidth: .infinity)
        }
    }

    private var links: some View {
        HStack {
            Button("Settings") { send(.select(.settings)) }
            Spacer()
            Button("Quit MacStetho") { send(.quitApp) }
        }
        .buttonStyle(.plain)
        .type(.body, 12.5)
        .foregroundStyle(Theme.Palette.textMute)
    }
}
