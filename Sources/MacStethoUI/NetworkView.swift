import MacStethoScreens
import SwiftUI

/// The Network page: the day's traffic on the left, the doctor or one app on the right.
struct NetworkPageView: View {
    let content: NetworkPageContent
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            Scrolling { left }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            side.frame(width: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var left: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            if content.needsCheck || content.failed {
                Button(content.failed ? "Check again" : "Check now") { send(.start) }
                    .buttonStyle(StethoButtonStyle())
            }
            TrendGraphView(graph: content.graph)
            list
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text(content.listHeading).type(.display, 14, 700)
            if let message = content.emptyMessage {
                Text(message).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
            }
            ForEach(content.rows) { row in
                Button {
                    send(.networkPick(row.id == content.selected ? nil : row.id))
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(row.name).type(.body, 14, 600)
                            Text(row.note).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                        }
                        Spacer()
                        ProgressView(value: row.percent, total: 100)
                            .tint(row.tone == .warning ? Theme.Palette.warn : nil)
                            .frame(width: 80)
                        Text(row.value).type(.body, 13)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.name)
                .accessibilityAddTraits(row.id == content.selected ? .isSelected : [])
            }
        }
        .card()
    }

    @ViewBuilder private var side: some View {
        if let detail = content.detail {
            ResourceDetailView(detail: detail, mute: nil, send: send)
        } else {
            DoctorSays(
                mood: content.mood, speech: Speech(headline: content.advice.title, body: content.advice.text))
        }
    }
}
