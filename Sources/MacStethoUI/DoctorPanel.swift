import MacStethoScreens
import SwiftUI

/// The doctor in the right panel, with a bubble above. The words scroll when they do not fit. The actions stay in
/// a fixed bar at the bottom right of the bubble, with the main action rightmost, so they are never scrolled away.
struct DoctorPanel<Actions: View>: View {
    let mood: Mood
    let title: String
    let text: String
    /// Whether the bar below the words has anything in it.
    let hasActions: Bool
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: Theme.Space.medium) {
            bubble.frame(maxHeight: .infinity, alignment: .top)
            DoctorView(mood: mood, size: 150)
        }
    }

    private var bubble: some View {
        VStack(alignment: .trailing, spacing: Theme.Space.large) {
            Scrolling { words }.frame(maxHeight: .infinity, alignment: .top)
            if hasActions {
                VStack(spacing: Theme.Space.large) {
                    Rectangle().fill(Theme.Palette.textOnLight.opacity(0.15)).frame(height: 1)
                    HStack(spacing: Theme.Space.medium) { actions }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .foregroundStyle(Theme.Palette.textOnLight)
        .padding(Theme.Space.large)
        .background(Theme.Palette.text, in: RoundedRectangle(cornerRadius: Theme.Radius.xlarge))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text(title).type(.display, 17, 700)
            ForEach(Array(text.split(separator: "\n").enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph).type(.body, 14)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
