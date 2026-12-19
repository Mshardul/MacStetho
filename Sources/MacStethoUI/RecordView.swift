import MacStethoScreens
import SwiftUI

/// History, and the health report to share.
struct RecordView: View {
    let tab: RecordTab
    let history: HistoryContent
    let report: String?
    let send: (Command) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.large) {
            Tabs(tabs: RecordTab.allCases, selected: tab) { send(.recordTab($0)) }
            page.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    @ViewBuilder private var page: some View {
        if tab == .history {
            HistoryView(history: history, send: send)
        } else if let report {
            preview(report)
        } else {
            EmptyPage(title: "No report yet", text: "Run a checkup first, then I can write a report.") {
                RunCheckupButton(send: send)
            }
        }
    }

    private func preview(_ report: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            Scrolling { text(report) }.frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: Theme.Space.medium) {
                Button("Copy") { send(.copyReport) }.buttonStyle(StethoButtonStyle())
                Button("Save as text") { send(.saveReport) }.buttonStyle(StethoButtonStyle(isFilled: false))
            }
            .frame(width: 160, alignment: .leading)
        }
    }

    private func text(_ report: String) -> some View {
        Text(report)
            .font(.system(size: 12.5, design: .monospaced))
            .foregroundStyle(Theme.Palette.text)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
    }
}
