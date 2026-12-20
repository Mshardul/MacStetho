import MacStethoScreens
import SwiftUI

/// The Battery page: health and live lists on the left, the doctor or one app on the right.
struct BatteryPageView: View {
    let content: BatteryPageContent
    let send: (Command) -> Void

    var body: some View {
        ready
    }

    private var ready: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            Scrolling { left }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            side.frame(width: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var left: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            if content.needsCheck {
                Button(content.healthFailed == nil ? "Check now" : "Check again") { send(.start) }
                    .buttonStyle(StethoButtonStyle())
            }
            if let failed = content.healthFailed {
                Text(failed).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
            }
            if !content.tiles.isEmpty { tiles }
            if content.showGraphs { graphs }
            energy
            sleep
            devices
        }
    }

    private var tiles: some View {
        HStack(spacing: Theme.Space.medium) {
            ForEach(content.tiles, id: \.label) { tile in
                VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                    Text(tile.label).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                    Text(tile.value).type(.display, 21, 700).foregroundStyle(tileColour(tile.tone))
                    Text(tile.note).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
        }
    }

    private var graphs: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            HStack {
                Button("Capacity") { send(.batteryGraph(.capacity)) }
                    .buttonStyle(StethoButtonStyle(isFilled: !content.showingCharge))
                Button("Today's charge") { send(.batteryGraph(.today)) }
                    .buttonStyle(StethoButtonStyle(isFilled: content.showingCharge))
            }
            TrendGraphView(graph: content.showingCharge ? content.chargeGraph : content.capacityGraph)
        }
    }

    private var energy: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text("Using the most energy").type(.display, 14, 700)
            if let notice = content.energyNotice {
                Text(notice).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
            }
            ForEach(content.energy) { row in
                Button {
                    send(.batteryPick(row.id))
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(row.name).type(.body, 14, 600)
                            Text(row.note).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                        }
                        Spacer()
                        ProgressView(value: row.percent, total: 100).frame(width: 80)
                        Text(row.rank).type(.body, 13)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.name)
                .accessibilityAddTraits(row.id == content.selected ? .isSelected : [])
            }
        }
        .card()
    }

    private var sleep: some View {
        facts(title: "Keeping the Mac awake", rows: content.sleep, empty: content.sleepEmpty)
    }

    private var devices: some View {
        facts(title: "Bluetooth devices", rows: content.devices, empty: content.devicesEmpty)
    }

    private func facts(title: String, rows: [ResourcePageContent.Fact], empty: String?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text(title).type(.display, 14, 700)
            if let empty { Text(empty).type(.body, 13).foregroundStyle(Theme.Palette.textMute) }
            ForEach(rows, id: \.label) { fact in
                HStack {
                    Text(fact.label).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
                    Spacer()
                    Text(fact.value).type(.body, 13, 600)
                }
            }
        }
        .card()
    }

    @ViewBuilder private var side: some View {
        if let detail = content.detail {
            ResourceDetailView(detail: detail, mute: nil, send: send)
        } else {
            DoctorSays(
                mood: content.mood, speech: Speech(headline: content.advice.title, body: content.advice.text))
        }
    }

    private func tileColour(_ tone: ResourcePageContent.Tone) -> Color {
        switch tone {
        case .bad: Theme.Palette.bad
        case .warning: Theme.Palette.warn
        case .normal: Theme.Palette.textBright
        }
    }
}
