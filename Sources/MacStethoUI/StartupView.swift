import MacStethoScreens
import SwiftUI

/// The Startup page: what starts on its own on the left, the doctor or one item on the right.
struct StartupPageView: View {
    let content: StartupPageContent
    let send: (Command) -> Void

    var body: some View {
        switch content.state {
        case .ready:
            ready
        case .notRead:
            EmptyPage(title: content.advice.title, text: content.advice.text) {
                Button("Read the list") { send(.readStartup) }.buttonStyle(StethoButtonStyle())
            }
        case .reading:
            EmptyPage(title: content.advice.title, text: content.advice.text) { EmptyView() }
        case .couldNotCheck:
            EmptyPage(title: content.advice.title, text: content.advice.text) {
                Button("Check again") { send(.readStartup) }.buttonStyle(StethoButtonStyle())
            }
        }
    }

    private var ready: some View {
        ZStack {
            HStack(alignment: .top, spacing: Theme.Space.xlarge) {
                list
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    // The notes sit at the bottom left, over the list's edge, and push nothing aside.
                    .overlay(alignment: .bottomLeading) {
                        if !content.notices.isEmpty { NoticeView(lines: content.notices) }
                    }
                side.frame(width: 340)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            if let dialog = content.dialog { question(dialog) }
        }
    }

    @ViewBuilder private var list: some View {
        if let message = content.emptyMessage {
            Text(message)
                .type(.body, 14)
                .foregroundStyle(Theme.Palette.textMute)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Space.xlarge)
                .card()
        } else {
            Scrolling {
                VStack(spacing: 0) {
                    ForEach(content.rows) { row in
                        StartupRow(row: row, isSelected: row.id == content.selected, send: send)
                    }
                }
                .card()
            }
        }
    }

    @ViewBuilder private var side: some View {
        if let panel = content.panel, let id = content.selected {
            StartupPanel(panel: panel, id: id, send: send)
        } else {
            DoctorSays(
                mood: content.mood, speech: Speech(headline: content.advice.title, body: content.advice.text))
        }
    }

    private func question(_ dialog: StartupPageContent.Dialog) -> some View {
        ConfirmDialog(
            question: HistoryContent.Confirmation(
                title: dialog.title, text: dialog.text, confirm: dialog.confirm, cancel: dialog.cancel),
            mood: .overjoyed, confirm: { send(.confirmSwitchOff) }, cancel: { send(.cancelSwitchOff) })
    }
}

/// One item of the list: its name, owner and memory, and a switch when the app may change it.
private struct StartupRow: View {
    let row: StartupPageContent.Row
    let isSelected: Bool
    let send: (Command) -> Void

    var body: some View {
        HStack(spacing: Theme.Space.large) {
            Button {
                send(.startupPick(row.id))
            } label: {
                HStack(spacing: Theme.Space.large) {
                    VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                        Text(row.name).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright).lineLimit(1)
                        Text(row.note).type(.body, 12).foregroundStyle(Theme.Palette.textMute).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.memory)
                        .type(.body, 13, 600)
                        .foregroundStyle(Theme.Palette.text)
                        .lineLimit(1)
                        .frame(width: 96, alignment: .trailing)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(row.name), \(row.note), memory \(row.memory)")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            switchControl
        }
        .padding(.horizontal, Theme.Space.medium)
        .padding(.vertical, Theme.Space.small)
        .background(
            isSelected ? Theme.Palette.surface : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.medium)
        )
        .overlay {
            if isSelected { RoundedRectangle(cornerRadius: Theme.Radius.medium).strokeBorder(Theme.Palette.text) }
        }
    }

    /// A switch for the user's own items. The others have none: the panel says where to go.
    @ViewBuilder private var switchControl: some View {
        if row.canSwitch {
            Toggle(isOn: Binding(get: { row.isOn }, set: { send(.startupFlip(id: row.id, isOn: $0)) })) {
                Text("Start \(row.name) by itself")
            }
            .labelsHidden()
            .toggleStyle(SwitchStyle())
        } else {
            Color.clear.frame(width: 46, height: 27).accessibilityHidden(true)
        }
    }
}

/// What is known about the item picked, what switching it off loses, and the one button that changes it.
private struct StartupPanel: View {
    let panel: StartupPageContent.Panel
    let id: String
    let send: (Command) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Text(panel.title).type(.display, 17, 700).foregroundStyle(Theme.Palette.textBright)
            tag
            Text(panel.why).type(.body, 14).foregroundStyle(Theme.Palette.textMute)
            if !panel.lose.isEmpty { Text(panel.lose).type(.body, 14).foregroundStyle(Theme.Palette.text) }
            if let instructions = panel.instructions {
                Text(instructions).type(.body, 14).foregroundStyle(Theme.Palette.text)
            }
            if let status = panel.status { Text(status).type(.body, 14).foregroundStyle(Theme.Palette.text) }
            facts
            actions
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var tag: some View {
        Text(panel.tag)
            .type(.body, 12, 600)
            .foregroundStyle(Theme.Palette.warn)
            .padding(.horizontal, Theme.Space.small)
            .padding(.vertical, Theme.Space.xsmall)
            .overlay { Capsule().strokeBorder(Theme.Palette.warn) }
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            ForEach(panel.facts, id: \.label) { fact in
                HStack(alignment: .firstTextBaseline) {
                    Text(fact.label).foregroundStyle(Theme.Palette.textMute)
                    Spacer()
                    Text(fact.value).foregroundStyle(Theme.Palette.text)
                }
                .type(.body, 13)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// At the bottom right of the panel. Acts at once: the panel has been shown, so what is lost has been read.
    @ViewBuilder private var actions: some View {
        if panel.canSwitchOff || panel.canSwitchOn {
            HStack {
                Spacer()
                if panel.canSwitchOff {
                    Button("Switch off") { send(.startupFlip(id: id, isOn: false)) }.buttonStyle(StethoButtonStyle())
                } else {
                    Button("Switch on") { send(.startupFlip(id: id, isOn: true)) }.buttonStyle(StethoButtonStyle())
                }
            }
        }
    }
}
