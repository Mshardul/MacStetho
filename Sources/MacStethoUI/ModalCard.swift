import MacStethoScreens
import SwiftUI

/// A card over a darkened window: the doctor and a heading, the words, then the actions at the bottom right with
/// the main one rightmost. Pressing outside it answers with `dismiss`.
struct ModalCard<Extra: View>: View {
    let title: String
    let text: String
    let confirm: String
    /// The button that answers no. Nil for a dialog with one button, which still answers no when pressed outside.
    let cancel: String?
    let answer: (Bool) -> Void
    /// The doctor's face.
    var mood: Mood = .content
    /// Whether the main button can be pressed.
    var canConfirm = true
    @ViewBuilder let extra: Extra

    var body: some View {
        ZStack {
            Theme.Palette.scrim
                .contentShape(Rectangle())
                .onTapGesture { answer(false) }
            card
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.Space.large) {
            HStack(spacing: Theme.Space.large) {
                DoctorView(mood: mood, size: 76)
                Text(title).type(.display, 21, 700).foregroundStyle(Theme.Palette.textBright)
            }
            Text(text).type(.body, 14).foregroundStyle(Theme.Palette.textMute)
            extra
            HStack(spacing: Theme.Space.medium) {
                Spacer()
                if let cancel {
                    Button(cancel) { answer(false) }
                        .buttonStyle(StethoButtonStyle(isFilled: false))
                        .keyboardShortcut(.cancelAction)
                }
                Button(confirm) { answer(true) }
                    .buttonStyle(StethoButtonStyle())
                    .disabled(!canConfirm)
                    .opacity(canConfirm ? 1 : 0.4)
            }
        }
        .padding(Theme.Space.xlarge)
        .frame(width: 520, alignment: .leading)
        .background(Theme.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Radius.xlarge))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.xlarge).strokeBorder(Theme.Palette.lineStrong) }
        .shadow(color: Color(hex: 0x3D8FC4, opacity: 0.6), radius: 30)
        .accessibilityAddTraits(.isModal)
    }
}

/// The first-run dialog: one list of switches. Continue applies them; Skip all applies none.
struct OnboardingDialog: View {
    let content: OnboardingContent
    let send: (Command) -> Void

    var body: some View {
        ModalCard(
            title: content.title, text: content.text, confirm: content.confirm, cancel: content.skip,
            answer: { send($0 ? .finishOnboarding : .skipOnboarding) },
            extra: {
                VStack(spacing: Theme.Space.small) {
                    ForEach(content.rows, id: \.switchID) { row in
                        SettingRow(
                            title: row.name, note: row.note, isOn: row.isOn,
                            set: { send(.setOnboardingChoice(row.switchID, $0)) })
                    }
                }
            })
    }
}

/// The one-time question as the window closes.
struct CloseDialogView: View {
    let dialog: CloseDialog
    let send: (Command) -> Void

    var body: some View {
        ModalCard(
            title: dialog.title, text: dialog.text, confirm: dialog.confirm, cancel: dialog.cancel,
            answer: { yes in send(answer(yes)) }, extra: { EmptyView() })
    }

    private func answer(_ yes: Bool) -> Command {
        switch dialog {
        case .staysInMenuBar: yes ? .dismissCloseNotice : .quitApp
        case .askLogin: .answerLoginAtClose(yes)
        }
    }
}

/// "May I speak up?", asked once at the first serious problem.
struct AlertsAskDialog: View {
    let ask: BackgroundContent.AlertsAsk
    let send: (Command) -> Void

    var body: some View {
        ModalCard(
            title: ask.title, text: ask.text, confirm: ask.confirm, cancel: ask.cancel,
            answer: { send(.answerAlertsAsk($0)) }, extra: { EmptyView() })
    }
}

/// A title and one line with a switch, in a card. Both lines stay on one line, so every row is as high.
struct SettingRow: View {
    let title: String
    let note: String
    let isOn: Bool
    let set: (Bool) -> Void

    var body: some View {
        HStack(spacing: Theme.Space.large) {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(title).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright).lineLimit(1)
                Text(note).type(.body, 13).foregroundStyle(Theme.Palette.textMute).lineLimit(1)
            }
            Spacer()
            Toggle(title, isOn: Binding(get: { isOn }, set: set)).toggleStyle(SwitchStyle())
        }
        .card()
    }
}
