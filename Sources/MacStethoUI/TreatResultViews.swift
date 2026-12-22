import MacStethoScreens
import SwiftUI

/// Work in progress: how far it is, and a button to stop after the item in hand.
struct TreatingView: View {
    let progress: TreatProgressWords
    let send: (Command) -> Void

    var body: some View {
        EmptyPage(mood: .overjoyed, title: progress.title, text: progress.text) {
            VStack(spacing: Theme.Space.large) {
                ProgressBar(progress: progress.fraction, label: progress.title)
                Button(TreatWords.stop) { send(.stopTreating) }
                    .buttonStyle(StethoButtonStyle(isFilled: false))
                    .disabled(progress.stopping)
                    .opacity(progress.stopping ? 0.4 : 1)
            }
        }
    }
}

/// What a treatment did. A partly done one shows a summary only; the list is in the "What happened" dialog.
struct TreatDoneView: View {
    let result: TreatDone
    let send: (Command) -> Void

    var body: some View {
        EmptyPage(mood: result.mood, title: result.headline, text: result.text) {
            if result.isPartial {
                HStack(spacing: Theme.Space.medium) {
                    if result.canRetry {
                        Button(TreatWords.tryAgain) { send(.retryTreat) }.buttonStyle(StethoButtonStyle())
                    }
                    Button(TreatWords.leaveIt) { send(.finishTreat) }
                        .buttonStyle(StethoButtonStyle(isFilled: !result.canRetry))
                    Button(TreatWords.seeWhatHappened) { send(.showTreatDetails) }.buttonStyle(QuietButtonStyle())
                }
            } else {
                Button(TreatWords.done) { send(.finishTreat) }.buttonStyle(StethoButtonStyle())
            }
        }
    }
}

/// Nothing was removed, and why.
struct TreatRefusedView: View {
    let words: (title: String, text: String)
    let canStartNewList: Bool
    let send: (Command) -> Void

    var body: some View {
        EmptyPage(mood: .worried, title: words.title, text: words.text) {
            HStack(spacing: Theme.Space.medium) {
                Button(TreatWords.tryAgain) { send(.retryTreat) }.buttonStyle(StethoButtonStyle())
                if canStartNewList {
                    Button(TreatWords.startNewList) { send(.startNewList) }
                        .buttonStyle(StethoButtonStyle(isFilled: false))
                }
            }
        }
    }
}

/// The page once Done is pressed: the old list is not shown, and a new checkup brings it back.
struct TreatAfterView: View {
    let after: TreatAfter
    let send: (Command) -> Void

    var body: some View {
        EmptyPage(title: after.title, text: after.text) {
            Button(after.button) { send(after.command) }.buttonStyle(StethoButtonStyle())
        }
    }
}
