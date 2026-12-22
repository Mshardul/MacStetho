import MacStethoScreens
import SwiftUI

/// The dialogs of the Prescription page, over the whole window: the consent question, and "What happened".
struct TreatDialogs: View {
    let treat: TreatContent
    let send: (Command) -> Void

    /// Whether a dialog is open.
    static func isOpen(_ treat: TreatContent) -> Bool {
        switch treat.step {
        case .confirming: true
        case .done: treat.showingDetails
        default: false
        }
    }

    var body: some View {
        switch treat.step {
        case .confirming(let question):
            ModalCard(
                title: question.title, text: question.text, confirm: question.confirm, cancel: question.cancel,
                answer: { send($0 ? .confirmTreat : .cancelReview) }, mood: question.mood,
                canConfirm: question.canConfirm,
                extra: {
                    VStack(alignment: .leading, spacing: Theme.Space.large) {
                        listed(question.lines)
                        if let second = question.second { secondQuestion(second, sure: question.secondConfirmed) }
                    }
                })
        case .done(let result) where treat.showingDetails:
            ModalCard(
                title: TreatWords.detailsTitle, text: result.detailsText, confirm: TreatWords.close, cancel: nil,
                answer: { _ in send(.closeTreatDetails) }, mood: result.mood,
                extra: { listed(result.details) })
        default:
            EmptyView()
        }
    }

    /// The list scrolls inside the dialog when it is long, so the buttons below it stay where they are.
    private func listed(_ lines: [TreatLine]) -> some View {
        ViewThatFits(in: .vertical) {
            TreatLinesView(lines: lines)
            ScrollView { TreatLinesView(lines: lines) }.frame(height: 260)
        }
    }

    private func secondQuestion(_ text: String, sure: Bool) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.medium) {
            TreatCheckbox(name: text, isOn: sure) { send(.setSecondConfirmed($0)) }
            Text(text).type(.body, 14).foregroundStyle(Theme.Palette.text)
        }
    }
}
