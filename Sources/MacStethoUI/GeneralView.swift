import MacStethoScreens
import SwiftUI

/// Settings > General.
struct GeneralView: View {
    let general: GeneralContent
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            mood.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            DoctorSays(mood: .content, speech: general.speech)
                .frame(width: 300)
        }
        .overlay(alignment: .bottomLeading) {
            if let message = general.message { NoticeView(lines: [message]) }
        }
    }

    private var mood: some View {
        HStack(spacing: Theme.Space.large) {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text("The doctor's mood follows your Mac")
                    .type(.body, 14, 600)
                    .foregroundStyle(Theme.Palette.textBright)
                Text("Off: the doctor stays content. Findings and alerts do not change.")
                    .type(.body, 13)
                    .foregroundStyle(Theme.Palette.textMute)
            }
            Spacer()
            Toggle(
                "The doctor's mood follows your Mac",
                isOn: Binding(get: { general.moodFollowsMac }, set: { send(.setMoodFollows($0)) })
            )
            .toggleStyle(SwitchStyle())
        }
        .card()
    }
}
