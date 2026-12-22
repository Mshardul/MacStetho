import MacStethoScreens
import SwiftUI

/// The findings with a tick box each, the total box under them, and the chosen finding's explanation beside them.
struct TreatPickingView: View {
    let treat: TreatContent
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            VStack(spacing: Theme.Space.medium) {
                Scrolling { list }.frame(maxHeight: .infinity, alignment: .top)
                if let total = treat.total { TreatTotalBox(total: total, problem: treat.listProblem, send: send) }
            }
            .frame(maxWidth: .infinity)
            side.frame(width: 340)
        }
    }

    private var list: some View {
        VStack(spacing: Theme.Space.small) {
            ForEach(treat.items) { item in row(item) }
        }
    }

    private func row(_ item: TreatItem) -> some View {
        let isOn = item.id == treat.selected
        return HStack(spacing: Theme.Space.medium) {
            if item.canPick {
                TreatCheckbox(name: item.title, isOn: item.picked) { _ in send(.togglePick(item.id)) }
            }
            Button {
                send(.choose(item.id))
            } label: {
                label(item)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? .isSelected : [])
        }
        .card()
        .overlay {
            if isOn { RoundedRectangle(cornerRadius: Theme.Radius.large).strokeBorder(Theme.Palette.text) }
        }
    }

    private func label(_ item: TreatItem) -> some View {
        HStack(spacing: Theme.Space.medium) {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(item.title).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright)
                if item.risk == nil {
                    Text(item.summary).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
                }
            }
            Spacer(minLength: Theme.Space.medium)
            if let risk = item.risk {
                Text(item.summary).type(.display, 14, 700).foregroundStyle(Theme.Palette.textBright)
                RiskBadge(risk: risk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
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
            if let risk = item.risk { RiskBadge(risk: risk) }
            Text(item.explanation).type(.body, 14).foregroundStyle(Theme.Palette.textMute)
            if item.risk == nil, !item.summary.isEmpty {
                Text(item.summary).type(.body, 14, 600).foregroundStyle(Theme.Palette.text)
            }
            if !treat.chosenItems.isEmpty { TreatLinesView(lines: treat.chosenItems) }
            Button("Ignore this") { send(.ignore(item.id)) }
                .buttonStyle(StethoButtonStyle(isFilled: false))
                .disabled(!treat.canIgnore)
                .opacity(treat.canIgnore ? 1 : 0.4)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// What the picked findings would free, and the button that asks for the consent dialog.
struct TreatTotalBox: View {
    let total: TreatTotal
    let problem: String?
    let send: (Command) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            if let problem {
                Text(problem).type(.body, 13).foregroundStyle(Theme.Palette.warn)
                Button(TreatWords.tryAgain) { send(.retryList) }
                    .buttonStyle(StethoButtonStyle(isFilled: false))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            HStack(spacing: Theme.Space.large) {
                VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                    Text(total.label)
                        .type(.body, 13)
                        .foregroundStyle(total.warns ? Theme.Palette.bad : Theme.Palette.textMute)
                    figure
                }
                Spacer(minLength: Theme.Space.large)
                Button(TreatWords.review) { send(.review) }
                    .buttonStyle(StethoButtonStyle())
                    .disabled(!total.canReview)
                    .opacity(total.canReview ? 1 : 0.4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    @ViewBuilder private var figure: some View {
        if let after = total.freeAfter {
            HStack(spacing: Theme.Space.small) {
                if let now = total.freeNow {
                    Text(now).foregroundStyle(Theme.Palette.textMute)
                    Text(TreatWords.between).type(.body, 16).foregroundStyle(Theme.Palette.textMute)
                }
                Text(after).foregroundStyle(Theme.Palette.healthy)
            }
            .type(.display, 28, 800)
        } else {
            Text(total.freeNow ?? total.picked).type(.display, 28, 800).foregroundStyle(Theme.Palette.textBright)
        }
    }
}
