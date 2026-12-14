import MacStethoScreens
import SwiftUI

/// The findings that are not ignored, and the chosen one's explanation.
struct TreatView: View {
    let treat: TreatContent
    let send: (Command) -> Void

    var body: some View {
        Group {
            if let empty = treat.empty {
                TreatEmptyView(empty: empty, send: send)
            } else {
                HStack(alignment: .top, spacing: Theme.Space.xlarge) {
                    Scrolling { list }.frame(maxWidth: .infinity)
                    side.frame(width: 340)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .bottomLeading) {
            if let message = treat.message { NoticeView(lines: [message]) }
        }
    }

    private var list: some View {
        VStack(spacing: Theme.Space.small) {
            ForEach(treat.items) { item in row(item) }
        }
    }

    private func row(_ item: TreatItem) -> some View {
        let isOn = item.id == treat.selected
        return Button {
            send(.choose(item.id))
        } label: {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(item.title).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright)
                Text(item.summary).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .overlay {
                if isOn { RoundedRectangle(cornerRadius: Theme.Radius.large).strokeBorder(Theme.Palette.text) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private var side: some View {
        if let item = treat.items.first(where: { $0.id == treat.selected }) {
            detail(item)
        } else {
            DoctorSays(mood: treat.mood, speech: treat.speech)
        }
    }

    private func detail(_ item: TreatItem) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Text(item.title).type(.display, 17, 700).foregroundStyle(Theme.Palette.textBright)
            Text(item.explanation).type(.body, 14).foregroundStyle(Theme.Palette.textMute)
            Text(item.summary).type(.body, 14, 600).foregroundStyle(Theme.Palette.text)
            Button("Ignore this") { send(.ignore(item.id)) }
                .buttonStyle(StethoButtonStyle(isFilled: false))
                .disabled(!treat.canIgnore)
                .opacity(treat.canIgnore ? 1 : 0.4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// Why the Treat page has nothing to list.
private struct TreatEmptyView: View {
    let empty: TreatContent.Empty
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

    private var words: (title: String, text: String) {
        switch empty {
        case .notChecked: ("Nothing checked yet", "Run a checkup first.")
        case .couldNotCheck: ("I could not check your disk", "Try again from Scan.")
        case .switchedOff: ("Every check is switched off", "Switch one on in your settings file.")
        case .nothingFound: ("Nothing to treat", "I checked only your disk, and found nothing to treat.")
        case .allIgnored: ("Everything I found is ignored", "")
        }
    }
}
