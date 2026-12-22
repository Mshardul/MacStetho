import MacStethoScreens
import SwiftUI

/// The doctor in the middle of an otherwise empty page, with a few words.
struct EmptyPage<Below: View>: View {
    var mood: Mood = .content
    let title: String
    let text: String
    @ViewBuilder let below: Below

    var body: some View {
        VStack(spacing: Theme.Space.medium) {
            DoctorView(mood: mood, size: 220)
            Text(title).type(.display, 21, 700).foregroundStyle(Theme.Palette.textBright)
            Text(text)
                .type(.body, 14)
                .foregroundStyle(Theme.Palette.textMute)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380, minHeight: 42, alignment: .top)
            below
        }
        .padding(.top, 56)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// Runs a checkup from another page and shows it.
struct RunCheckupButton: View {
    let send: (Command) -> Void

    var body: some View {
        Button("Run checkup") {
            send(.start)
            send(.select(.scan))
        }
        .buttonStyle(StethoButtonStyle())
    }
}

/// Before the first checkup.
struct WelcomeView: View {
    let send: (Command) -> Void

    var body: some View {
        EmptyPage(
            title: "Shall I take a look?",
            text: "A checkup only reads. Nothing is deleted, quit or paused unless you say so, "
                + "and nothing about your files leaves this Mac."
        ) {
            HStack(spacing: Theme.Space.medium) {
                Button("Run first checkup") { send(.start) }.buttonStyle(StethoButtonStyle())
                Button("What gets checked?") { send(.showCheckList) }
                    .buttonStyle(StethoButtonStyle(isFilled: false))
            }
        }
    }
}

/// While a checkup runs.
struct CheckingView: View {
    let progress: Double

    var body: some View {
        EmptyPage(
            title: "Listening to your Mac", text: "Checking disk space, processor use and memory."
        ) {
            ProgressBar(progress: progress)
        }
    }
}

/// A page that has nothing in it yet.
struct NotBuiltView: View {
    var body: some View {
        EmptyPage(title: "Not built yet", text: "I cannot look at this yet. It is coming.") { EmptyView() }
    }
}
