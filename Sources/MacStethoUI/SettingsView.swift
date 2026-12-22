import MacStethoScreens
import SwiftUI

/// The settings. Only the General, Alerts, Folders and Ignored tabs are built.
struct SettingsView: View {
    let tab: SettingsTab
    let general: GeneralContent
    let background: BackgroundContent
    let ignored: IgnoredContent
    let projectFolders: ProjectFoldersContent
    /// Asks for a folder, by its name from the home folder. Nil if none was chosen.
    let chooseFolder: @MainActor () -> String?
    let send: (Command) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.large) {
            Tabs(tabs: SettingsTab.allCases, selected: tab) { send(.settingsTab($0)) }
            page.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    @ViewBuilder private var page: some View {
        switch tab {
        case .general: GeneralView(general: general, background: background, send: send)
        case .alerts: AlertsView(background: background, send: send)
        case .folders: ProjectFoldersView(folders: projectFolders, chooseFolder: chooseFolder, send: send)
        case .ignored: IgnoredView(ignored: ignored, send: send)
        default: NotBuiltView()
        }
    }
}

/// What is ignored, or why that cannot be said.
private struct IgnoredView: View {
    let ignored: IgnoredContent
    let send: (Command) -> Void

    private static let help = Speech(
        headline: "Left alone",
        body: "I leave these alone unless they get worse. Press Ignore this on anything I find.")

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            left.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            DoctorSays(mood: ignored.mood, speech: Self.help)
                .frame(width: 300)
        }
        .overlay(alignment: .bottomLeading) {
            if let message = ignored.message { NoticeView(lines: [message]) }
        }
    }

    @ViewBuilder private var left: some View {
        switch ignored.state {
        case .loading:
            Text("Reading your list.").type(.body, 14).foregroundStyle(Theme.Palette.textMute)
        case .unreadable:
            unreadable
        case .ready:
            Scrolling { rows }
        }
    }

    private var unreadable: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Text("I cannot read your ignore list, so I am showing everything.")
                .type(.body, 14)
                .foregroundStyle(Theme.Palette.text)
            HStack(spacing: Theme.Space.medium) {
                Button("Try again") { send(.retryList) }.buttonStyle(StethoButtonStyle())
                Button("Show the file") { send(.showListFile) }
                    .buttonStyle(StethoButtonStyle(isFilled: false))
                Button("Start a new list") { send(.startNewList) }
                    .buttonStyle(StethoButtonStyle(isFilled: false))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var rows: some View {
        VStack(spacing: Theme.Space.small) {
            if ignored.rows.isEmpty {
                row(title: "Nothing is ignored", note: "I suggest everything I find.", id: nil)
            }
            ForEach(ignored.rows) { entry in row(title: entry.title, note: entry.note, id: entry.id) }
        }
    }

    private func row(title: String, note: String, id: String?) -> some View {
        HStack(spacing: Theme.Space.large) {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text(title).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright)
                Text(note).type(.body, 13).foregroundStyle(Theme.Palette.textMute)
            }
            Spacer()
            if let id {
                Button("Stop ignoring") { send(.stopIgnoring(id)) }
                    .buttonStyle(StethoButtonStyle(isFilled: false))
            }
        }
        .card()
    }
}
