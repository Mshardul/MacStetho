import MacStethoScreens
import SwiftUI

/// Record > History: the chart and the saved checkups on the left, the doctor on the right.
struct HistoryView: View {
    let history: HistoryContent
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            VStack(spacing: Theme.Space.medium) {
                TrendGraphView(graph: history.graph)
                Scrolling { list }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            panel.frame(width: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay {
            if let question = history.confirmation {
                ConfirmDialog(
                    question: question, confirm: { send(.clearHistory) }, cancel: { send(.cancelClearHistory) })
            }
        }
    }

    @ViewBuilder private var list: some View {
        if !history.rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(history.rows) { row in
                    VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                        Text(row.time).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright)
                        Text(row.summary).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Theme.Space.medium)
                    .padding(.vertical, Theme.Space.small)
                    .accessibilityElement(children: .combine)
                }
            }
            .card()
        }
    }

    private var panel: some View {
        DoctorPanel(
            mood: history.mood, title: history.doctorTitle, text: history.doctorText,
            hasActions: history.offersClear || history.offersCheckup
        ) {
            if history.offersClear {
                Button("Clear history") { send(.askToClearHistory) }.buttonStyle(StethoButtonStyle(onLight: true))
            }
            if history.offersCheckup {
                Button("Run checkup") {
                    send(.start)
                    send(.select(.scan))
                }
                .buttonStyle(StethoButtonStyle(onLight: true))
            }
        }
    }
}
