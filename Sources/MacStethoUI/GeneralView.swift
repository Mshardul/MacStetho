import MacStethoScreens
import SwiftUI

/// Settings > General.
struct GeneralView: View {
    let general: GeneralContent
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            VStack(spacing: Theme.Space.medium) {
                mood
                keepHistory
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            DoctorSays(mood: .content, speech: general.speech)
                .frame(width: 300)
        }
        .overlay(alignment: .bottomLeading) {
            if let message = general.message { NoticeView(lines: [message]) }
        }
    }

    private var mood: some View {
        row(
            title: "The doctor's mood follows your Mac",
            note: "Off: the doctor stays content. Findings and alerts do not change.",
            isOn: general.moodFollowsMac, set: { send(.setMoodFollows($0)) })
    }

    private var keepHistory: some View {
        row(
            title: "Keep a history of my checkups",
            note: "Each checkup adds its numbers to a private history. Off: nothing new is saved, and what is "
                + "saved stays until you clear it.",
            isOn: general.keepHistory, set: { send(.setKeepHistory($0)) })
    }

    private func row(title: String, note: String, isOn: Bool, set: @escaping (Bool) -> Void) -> some View {
        HStack(spacing: Theme.Space.large) {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(title).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright)
                Text(note).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
            }
            Spacer()
            Toggle(title, isOn: Binding(get: { isOn }, set: set)).toggleStyle(SwitchStyle())
        }
        .card()
    }
}
