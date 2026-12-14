import MacStethoScreens
import SwiftUI

/// The tabs at the top of a page.
struct Tabs<Tab: Hashable & RawRepresentable>: View where Tab.RawValue == String {
    let tabs: [Tab]
    let selected: Tab
    let select: (Tab) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs, id: \.self) { tab in item(tab) }
        }
        .padding(3)
        .background(Theme.Palette.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.medium))
    }

    private func item(_ tab: Tab) -> some View {
        let isOn = tab == selected
        return Button {
            select(tab)
        } label: {
            Text(tab.rawValue)
                .type(.body, 13, isOn ? 600 : 400)
                .foregroundStyle(isOn ? Theme.Palette.textOnLight : Theme.Palette.textMute)
                .padding(.horizontal, Theme.Space.medium)
                .padding(.vertical, 6)
                .background(isOn ? Theme.Palette.text : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Content that scrolls only when it does not fit.
struct Scrolling<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
    }
}

extension View {
    /// The wash and border of a card.
    func card() -> some View {
        padding(Theme.Space.large)
            .background(Theme.Palette.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.large))
            .overlay { RoundedRectangle(cornerRadius: Theme.Radius.large).strokeBorder(Theme.Palette.line) }
    }
}

/// The doctor with a few words above.
struct DoctorSays: View {
    let mood: Mood
    let speech: Speech

    var body: some View {
        VStack(spacing: Theme.Space.medium) {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(speech.headline).type(.display, 17, 700)
                Text(speech.body).type(.body, 14)
            }
            .foregroundStyle(Theme.Palette.textOnLight)
            .padding(Theme.Space.large)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Palette.text, in: RoundedRectangle(cornerRadius: Theme.Radius.xlarge))
            .accessibilityElement(children: .combine)
            DoctorView(mood: mood, size: 150)
        }
    }
}
