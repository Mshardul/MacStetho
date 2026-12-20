import MacStethoScreens
import SwiftUI

/// The Processes page: the three lists on the left, the doctor or one process on the right. It only reads.
struct ProcessesPageView: View {
    let content: ProcessesPageContent
    let send: (Command) -> Void

    var body: some View {
        switch content.state {
        case .ready:
            ready
        case .notRead:
            EmptyPage(title: content.advice.title, text: content.advice.text) {
                Button("Read the list") { send(.readProcesses) }.buttonStyle(StethoButtonStyle())
            }
        case .reading:
            EmptyPage(title: content.advice.title, text: content.advice.text) { EmptyView() }
        case .couldNotCheck:
            EmptyPage(title: content.advice.title, text: content.advice.text) {
                Button("Check again") { send(.readProcesses) }.buttonStyle(StethoButtonStyle())
            }
        }
    }

    private var ready: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            VStack(alignment: .leading, spacing: Theme.Space.medium) {
                Tabs(tabs: ProcessesView.allCases, selected: content.view) { send(.processesView($0)) }
                if content.view == .all { SearchBox(query: content.query, send: send) }
                ProcessesList(content: content, send: send)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // The note sits at the bottom left, over the list's edge, and pushes nothing aside.
            .overlay(alignment: .bottomLeading) {
                if let notice = content.notice { NoticeView(lines: [notice]) }
            }
            side.frame(width: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

/// The box that narrows the All list by name or owning app.
private struct SearchBox: View {
    let query: String
    let send: (Command) -> Void

    var body: some View {
        TextField(
            "Search by name or app", text: Binding(get: { query }, set: { send(.processesSearch($0)) })
        )
        .textFieldStyle(.plain)
        .type(.body, 14)
        .foregroundStyle(Theme.Palette.text)
        .padding(.horizontal, Theme.Space.medium)
        .padding(.vertical, Theme.Space.small)
        .background(Theme.Palette.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.medium))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.medium).strokeBorder(Theme.Palette.line) }
        .accessibilityLabel("Search processes")
    }
}
