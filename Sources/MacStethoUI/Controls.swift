import SwiftUI

/// The filled and outlined buttons of the mockups.
struct StethoButtonStyle: ButtonStyle {
    var isFilled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.display, 13.5, 700)
            .foregroundStyle(isFilled ? Theme.Palette.textOnLight : Theme.Palette.text)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(isFilled ? Theme.Palette.text : .clear, in: RoundedRectangle(cornerRadius: 9))
            .overlay {
                if !isFilled { RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.Palette.lineStrong) }
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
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

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Theme.Palette.lineSoft)
            Capsule().fill(Theme.Palette.healthy).frame(width: width * min(max(progress, 0), 1))
        }
        .frame(width: width, height: 10)
        .accessibilityElement()
        .accessibilityLabel("Checkup progress")
        .accessibilityValue("\(Int(min(max(progress, 0), 1) * 100)) percent")
    }
}
