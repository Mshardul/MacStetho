import MacStethoScreens
import SwiftUI

/// The Processor or Memory page: the processes on the left, the doctor or one process on the right. It only reads.
struct ResourcePageView: View {
    let content: ResourcePageContent
    var mute: BackgroundContent.MuteOffer?
    let send: (Command) -> Void

    var body: some View {
        switch content.state {
        case .ready:
            ready
        case .notChecked:
            EmptyPage(title: content.advice.title, text: content.advice.text) { RunCheckupButton(send: send) }
        case .couldNotCheck:
            EmptyPage(title: content.advice.title, text: content.advice.text) { CheckAgainButton(send: send) }
        case .checking, .switchedOff:
            EmptyPage(title: content.advice.title, text: content.advice.text) { EmptyView() }
        }
    }

    private var ready: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            VStack(spacing: Theme.Space.medium) {
                trends
                Scrolling { list }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            side.frame(width: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(content.rows) { row in
                ResourceRowView(row: row, isSelected: row.id == content.selected) { send(.pick(row.id)) }
            }
        }
        .card()
    }

    @ViewBuilder private var trends: some View {
        if !content.graph.yLabels.isEmpty { TrendGraphView(graph: content.graph) }
    }

    @ViewBuilder private var side: some View {
        if let detail = content.detail {
            ResourceDetailView(detail: detail, mute: mute, send: send)
        } else {
            DoctorSays(
                mood: content.mood, speech: Speech(headline: content.advice.title, body: content.advice.text))
        }
    }
}

/// Runs the checkup again, from a page that could not read.
private struct CheckAgainButton: View {
    let send: (Command) -> Void

    var body: some View {
        Button("Check again") {
            send(.start)
            send(.select(.scan))
        }
        .buttonStyle(StethoButtonStyle())
    }
}

/// One process of the list: its name, what it belongs to, a bar and its amount.
private struct ResourceRowView: View {
    let row: ResourcePageContent.Row
    let isSelected: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: Theme.Space.large) {
                VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                    Text(row.name).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright)
                    if !words.isEmpty {
                        Text(words).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                bar
                Text(row.value)
                    .type(.body, 13, 600)
                    .foregroundStyle(Theme.Palette.text)
                    .frame(width: 64, alignment: .trailing)
            }
            .padding(.horizontal, Theme.Space.medium)
            .padding(.vertical, Theme.Space.small)
            .background(
                isSelected ? Theme.Palette.surface : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.medium)
            )
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: Theme.Radius.medium).strokeBorder(Theme.Palette.text)
                }
            }
            .opacity(row.isIgnored ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The note, with "Ignored" in front when a finding about it is ignored.
    private var words: String {
        guard row.isIgnored else { return row.note }
        return row.note.isEmpty ? "Ignored" : "Ignored. \(row.note)"
    }

    private var label: String {
        [row.name, words, row.value].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private var bar: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Theme.Palette.lineSoft)
            Capsule().fill(color).frame(width: 150 * min(max(row.fraction, 0), 1))
        }
        .frame(width: 150, height: 8)
    }

    private var color: Color {
        switch row.tone {
        case .normal: Theme.Palette.healthy
        case .warning: Theme.Palette.warn
        case .bad: Theme.Palette.bad
        }
    }
}

/// A process's line from the saved checkups: a small chart with its caption.
private struct SeriesView: View {
    let series: ResourcePageContent.Series
    private let height: CGFloat = 56

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
            GeometryReader { proxy in
                Path { path in
                    let points = place(width: proxy.size.width)
                    guard let first = points.first else { return }
                    path.move(to: first)
                    for point in points.dropFirst() { path.addLine(to: point) }
                }
                .stroke(Theme.Palette.healthy, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
            .frame(height: height)
            HStack {
                Text(series.caption)
                Spacer()
                Text("Now")
            }
            .type(.body, 12)
            .foregroundStyle(Theme.Palette.textMute)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(series.caption)
        .accessibilityValue("\(series.values.count) points drawn")
    }

    /// Oldest at the left, the largest value at the top.
    private func place(width: CGFloat) -> [CGPoint] {
        let count = series.values.count
        return series.values.enumerated().map { index, value in
            let across = count > 1 ? CGFloat(index) / CGFloat(count - 1) : 0.5
            return CGPoint(x: across * width, y: height * (1 - CGFloat(min(max(value, 0), 100)) / 100))
        }
    }
}

/// What is known about the process picked. It offers no action on the process: only muting its alert, when it
/// has one, and quiet links to the Processes page.
struct ResourceDetailView: View {
    let detail: ResourcePageContent.Detail
    let mute: BackgroundContent.MuteOffer?
    let send: (Command) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Text(detail.title).type(.display, 17, 700).foregroundStyle(Theme.Palette.textBright)
            if let tag = detail.tag { tagView(tag) }
            Text(detail.why).type(.body, 14).foregroundStyle(Theme.Palette.textMute)
            if !detail.note.isEmpty {
                Text(detail.note).type(.body, 14).foregroundStyle(Theme.Palette.text)
            }
            VStack(alignment: .leading, spacing: Theme.Space.small) {
                ForEach(detail.facts, id: \.label) { fact in
                    HStack(alignment: .firstTextBaseline) {
                        Text(fact.label).foregroundStyle(Theme.Palette.textMute)
                        Spacer()
                        Text(fact.value).foregroundStyle(Theme.Palette.text)
                    }
                    .type(.body, 13)
                    .accessibilityElement(children: .combine)
                }
            }
            if let extra = detail.extra { SeriesView(series: extra) }
            if let mute { muteControl(mute) }
            if !detail.links.isEmpty { links }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    /// Quiet text buttons at the bottom right, the main one rightmost.
    private var links: some View {
        HStack(spacing: Theme.Space.large) {
            Spacer()
            ForEach(Array(detail.links.enumerated()), id: \.offset) { _, link in
                Button(title(link)) { send(command(link)) }
                    .buttonStyle(.plain)
                    .type(.body, 13, 600)
                    .foregroundStyle(Theme.Palette.text)
                    .underline()
            }
        }
    }

    private func title(_ link: ResourcePageContent.Link) -> String {
        switch link {
        case .showInProcesses: "Show in Processes"
        case .showPorts: "Show ports"
        }
    }

    private func command(_ link: ResourcePageContent.Link) -> Command {
        switch link {
        case .showInProcesses(let name, let startedAt): .showInProcesses(name: name, startedAt: startedAt)
        case .showPorts: .showPorts
        }
    }

    @ViewBuilder private func muteControl(_ mute: BackgroundContent.MuteOffer) -> some View {
        if mute.isMuted {
            Text(mute.mutedMessage).type(.body, 13).foregroundStyle(Theme.Palette.text)
            Button("Undo") { send(.undoMute(mute.id)) }.buttonStyle(StethoButtonStyle(isFilled: false))
        } else {
            Button("Mute for today") { send(.muteToday(mute.id)) }.buttonStyle(StethoButtonStyle(isFilled: false))
        }
    }

    private func tagView(_ tag: String) -> some View {
        let color =
            switch detail.tagTone {
            case .normal: Theme.Palette.unknown
            case .warning: Theme.Palette.warn
            case .bad: Theme.Palette.bad
            }
        return Text(tag)
            .type(.body, 12, 600)
            .foregroundStyle(color)
            .padding(.horizontal, Theme.Space.small)
            .padding(.vertical, Theme.Space.xsmall)
            .overlay { Capsule().strokeBorder(color) }
    }
}
