import MacStethoCore
import MacStethoScreens
import SwiftUI

/// A tick box. It is drawn here, and tells VoiceOver its name and whether it is ticked.
struct TreatCheckbox: View {
    let name: String
    let isOn: Bool
    let set: (Bool) -> Void

    var body: some View {
        Button {
            set(!isOn)
        } label: {
            RoundedRectangle(cornerRadius: Theme.Radius.small)
                .fill(isOn ? Theme.Palette.text : .clear)
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.small)
                        .strokeBorder(isOn ? Theme.Palette.text : Theme.Palette.lineStrong, lineWidth: 1.5)
                }
                .overlay {
                    if isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(Theme.Palette.textOnLight)
                    }
                }
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(name, isOn: Binding(get: { isOn }, set: set))
        }
    }
}

/// How much removing a finding can cost. VoiceOver reads its name.
struct RiskBadge: View {
    let risk: Risk

    var body: some View {
        let color =
            switch risk {
            case .safe: Theme.Palette.healthy
            case .careful: Theme.Palette.warn
            case .risky: Theme.Palette.bad
            }
        Text(TreatWords.riskName(risk))
            .type(.body, 12, 600)
            .foregroundStyle(color)
            .padding(.horizontal, Theme.Space.medium)
            .padding(.vertical, Theme.Space.xsmall)
            .overlay { Capsule().strokeBorder(color) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TreatWords.riskName(risk))
    }
}

/// A plain text button for the least important action of a group.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.display, 13.5, 700)
            .foregroundStyle(Theme.Palette.textMute)
            .padding(.horizontal, Theme.Space.large)
            .padding(.vertical, 10)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
    }
}

/// Names and what goes with them, one to a line.
struct TreatLinesView: View {
    let lines: [TreatLine]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                if index > 0 { Rectangle().fill(Theme.Palette.lineSoft).frame(height: 1) }
                HStack(spacing: Theme.Space.large) {
                    Text(line.name).type(.body, 14).foregroundStyle(Theme.Palette.text)
                    Spacer(minLength: Theme.Space.large)
                    Text(line.value).type(.display, 14, 700).foregroundStyle(Theme.Palette.textBright)
                }
                .padding(.vertical, Theme.Space.small)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
