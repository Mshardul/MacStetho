import SwiftUI

/// The filled and outlined buttons of the mockups.
struct StethoButtonStyle: ButtonStyle {
    var isFilled = true
    /// For a button inside the light doctor bubble, where the usual colours would vanish.
    var onLight = false
    /// Space at each side of the label. The menu bar panel has less room than the window.
    var sidePadding: CGFloat = 20

    func makeBody(configuration: Configuration) -> some View {
        let ink = onLight ? Theme.Palette.textOnLight : Theme.Palette.text
        let paper = onLight ? Theme.Palette.text : Theme.Palette.textOnLight
        return configuration.label
            .type(.display, 13.5, 700)
            .foregroundStyle(isFilled ? paper : ink)
            .padding(.horizontal, sidePadding)
            .lineLimit(1)
            .padding(.vertical, 10)
            .background(isFilled ? ink : .clear, in: RoundedRectangle(cornerRadius: 9))
            .overlay {
                if !isFilled {
                    RoundedRectangle(cornerRadius: 9).strokeBorder(
                        onLight ? Theme.Palette.textOnLight : Theme.Palette.lineStrong)
                }
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
    }
}

/// The switch of the mockups. It is drawn here, since a system switch cannot be drawn in a test.
struct SwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Capsule()
                .fill(configuration.isOn ? Theme.Dog.mint : Theme.Palette.switchOff)
                .frame(width: 46, height: 27)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(Theme.Dog.glint).frame(width: 21, height: 21).padding(3)
                }
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// A message at the edge of the screen.
struct NoticeView: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
            ForEach(lines, id: \.self) { line in Text(line) }
        }
        .type(.body, 13)
        .foregroundStyle(Theme.Palette.text)
        .padding(.horizontal, Theme.Space.large)
        .padding(.vertical, Theme.Space.medium)
        .background(Theme.Palette.bgDeep, in: RoundedRectangle(cornerRadius: Theme.Radius.medium))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.medium).strokeBorder(Theme.Palette.warn) }
    }
}

/// How far a checkup is.
struct ProgressBar: View {
    let progress: Double
    var width: CGFloat = 450
    /// What VoiceOver calls the bar.
    var label = "Checkup progress"

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Theme.Palette.lineSoft)
            Capsule().fill(Theme.Palette.healthy).frame(width: width * min(max(progress, 0), 1))
        }
        .frame(width: width, height: 10)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(min(max(progress, 0), 1) * 100)) percent")
    }
}
