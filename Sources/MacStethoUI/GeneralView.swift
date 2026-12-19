import MacStethoScreens
import SwiftUI

/// Settings > General.
struct GeneralView: View {
    let general: GeneralContent
    let background: BackgroundContent
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            Scrolling { rows }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            DoctorSays(mood: .content, speech: background.generalSpeech ?? general.speech)
                .frame(width: 300)
        }
        .overlay(alignment: .bottomLeading) { messages }
    }

    private var rows: some View {
        VStack(spacing: Theme.Space.medium) {
            SettingRow(
                title: "The doctor's mood follows your Mac", note: "Off: the doctor stays content.",
                isOn: general.moodFollowsMac, set: { send(.setMoodFollows($0)) })
            SettingRow(
                title: "Keep a history of my checkups", note: "Saved as numbers, encrypted.",
                isOn: general.keepHistory, set: { send(.setKeepHistory($0)) })
            ForEach(background.generalRows, id: \.id) { row in
                SettingRow(
                    title: row.title, note: row.note, isOn: row.isOn,
                    set: { send(row.id == .monitoring ? .setMonitoring($0) : .setOpenAtLogin($0)) })
            }
            SettingRow(
                title: "Grey menu bar icon", note: "Off: the icon keeps its colours.", isOn: background.greyIcon,
                set: { send(.setGreyIcon($0)) })
        }
    }

    @ViewBuilder private var messages: some View {
        if let message = background.loginMessage {
            HStack(spacing: Theme.Space.medium) {
                NoticeView(lines: [message])
                Button("Open System Settings") { send(.openLoginSettings) }.buttonStyle(StethoButtonStyle())
            }
        } else if let message = general.message {
            NoticeView(lines: [message])
        }
    }
}

/// Settings > Alerts: one switch for each kind, and the problems muted for today.
struct AlertsView: View {
    let background: BackgroundContent
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            Scrolling { rows }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            DoctorSays(mood: background.alertsMessage == nil ? .content : .puzzled, speech: background.alertsSpeech)
                .frame(width: 300)
        }
        .overlay(alignment: .bottomLeading) {
            if let message = background.alertsMessage {
                HStack(spacing: Theme.Space.medium) {
                    NoticeView(lines: [message])
                    Button("Open System Settings") { send(.openNotificationSettings) }
                        .buttonStyle(StethoButtonStyle())
                }
            }
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            ForEach(background.alertRows, id: \.name) { row in
                if let kind = row.kind {
                    SettingRow(
                        title: row.name, note: row.note, isOn: row.isOn, set: { send(.setAlertType(kind, $0)) })
                } else {
                    notBuilt(row)
                }
            }
            if !background.muted.isEmpty {
                Text("Muted for today").type(.display, 15, 700).foregroundStyle(Theme.Palette.textBright)
                ForEach(background.muted, id: \.id) { muted in mutedRow(muted) }
            }
        }
    }

    private func notBuilt(_ row: BackgroundContent.AlertRow) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(row.name).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright).lineLimit(1)
                Text(row.note).type(.body, 13).foregroundStyle(Theme.Palette.textMute).lineLimit(1)
            }
            Spacer()
        }
        .card()
    }

    private func mutedRow(_ muted: BackgroundContent.MutedRow) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(muted.name).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright).lineLimit(1)
                Text("Muted until tomorrow.").type(.body, 13).foregroundStyle(Theme.Palette.textMute)
            }
            Spacer()
            Button("Unmute") { send(.unmute(muted.id)) }.buttonStyle(StethoButtonStyle(isFilled: false))
        }
        .card()
    }
}
