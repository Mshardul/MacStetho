import MacStethoScreens
import SwiftUI

/// Settings > Folders: where I look for build folders. Each is shown by its folder name only.
struct ProjectFoldersView: View {
    let folders: ProjectFoldersContent
    /// Asks for a folder. Returns its name from the home folder, or nil if none was chosen.
    let chooseFolder: @MainActor () -> String?
    let send: (Command) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.xlarge) {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                Scrolling { rows }.frame(maxHeight: .infinity, alignment: .top)
                Button(ProjectFolderWords.add) {
                    if let name = chooseFolder() { send(.addProjectFolder(name)) }
                }
                .buttonStyle(StethoButtonStyle())
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            DoctorSays(mood: folders.rows.isEmpty ? .attentive : .content, speech: folders.speech)
                .frame(width: 300)
        }
    }

    private var rows: some View {
        VStack(spacing: Theme.Space.small) {
            row(title: ProjectFolderWords.title, note: ProjectFolderWords.note, id: nil)
            if folders.rows.isEmpty {
                row(title: ProjectFolderWords.emptyName, note: ProjectFolderWords.emptyNote, id: nil)
            }
            ForEach(folders.rows) { folder in
                row(title: folder.name, note: ProjectFolderWords.rowNote, id: folder.id)
            }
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
                Button(ProjectFolderWords.remove) { send(.removeProjectFolder(id)) }
                    .buttonStyle(StethoButtonStyle(isFilled: false))
                    .accessibilityLabel("\(ProjectFolderWords.remove) \(title)")
            }
        }
        .card()
    }
}
