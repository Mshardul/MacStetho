import MacStethoScreens
import SwiftUI

/// A question over a darkened window, with its actions at the bottom right and the main one rightmost.
struct ConfirmDialog: View {
    let question: HistoryContent.Confirmation
    /// The doctor's face: attentive for a risky question, overjoyed for a careful one the user is about to act on.
    var mood: Mood = .attentive
    let confirm: () -> Void
    let cancel: () -> Void

    var body: some View {
        ZStack {
            Theme.Palette.scrim
                .contentShape(Rectangle())
                .onTapGesture(perform: cancel)
            dialog
        }
    }

    private var dialog: some View {
        VStack(alignment: .leading, spacing: Theme.Space.large) {
            HStack(spacing: Theme.Space.large) {
                DoctorView(mood: mood, size: 76)
                Text(question.title).type(.display, 21, 700).foregroundStyle(Theme.Palette.textBright)
            }
            Text(question.text).type(.body, 14).foregroundStyle(Theme.Palette.textMute)
            HStack(spacing: Theme.Space.medium) {
                Spacer()
                Button(question.cancel, action: cancel)
                    .buttonStyle(StethoButtonStyle(isFilled: false))
                    .keyboardShortcut(.cancelAction)
                Button(question.confirm, action: confirm).buttonStyle(StethoButtonStyle())
            }
        }
        .padding(Theme.Space.xlarge)
        .frame(width: 500, alignment: .leading)
        .background(Theme.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Radius.xlarge))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.xlarge).strokeBorder(Theme.Palette.lineStrong) }
        .shadow(color: Color(hex: 0x3D8FC4, opacity: 0.6), radius: 30)
        .accessibilityAddTraits(.isModal)
    }
}
