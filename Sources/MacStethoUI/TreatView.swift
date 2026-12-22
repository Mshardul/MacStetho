import MacStethoScreens
import SwiftUI

/// The Prescription page: the findings to pick from, or what a treatment is doing or did.
struct TreatView: View {
    let treat: TreatContent
    let send: (Command) -> Void

    var body: some View {
        page
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .overlay(alignment: .bottomLeading) {
                if let message = treat.message { NoticeView(lines: [message]) }
            }
    }

    @ViewBuilder private var page: some View {
        switch treat.step {
        case .treating(let progress):
            TreatingView(progress: progress, send: send)
        case .done(let result):
            TreatDoneView(result: result, send: send)
        case .refused:
            if let words = treat.refusedWords {
                TreatRefusedView(words: words, canStartNewList: treat.canStartNewList, send: send)
            }
        case .picking, .confirming:
            if let after = treat.afterTreatment {
                TreatAfterView(after: after, send: send)
            } else if let empty = treat.empty, let words = treat.emptyWords {
                TreatEmptyView(empty: empty, words: words, send: send)
            } else {
                TreatPickingView(treat: treat, send: send)
            }
        }
    }
}

/// Why the Treat page has nothing to list.
private struct TreatEmptyView: View {
    let empty: TreatContent.Empty
    let words: (title: String, text: String)
    let send: (Command) -> Void

    var body: some View {
        EmptyPage(title: words.title, text: words.text) {
            switch empty {
            case .notChecked:
                RunCheckupButton(send: send)
            case .allIgnored:
                Button("See ignored") { send(.seeIgnored) }.buttonStyle(StethoButtonStyle())
            case .couldNotCheck, .switchedOff, .nothingFound:
                EmptyView()
            }
        }
    }
}
