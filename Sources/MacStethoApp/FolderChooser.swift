import AppKit
import Foundation

/// Asks the user for a project folder and answers with its name from the home folder, such as "Documents/Code".
/// Nil if the panel is cancelled or the folder is not inside the home folder.
@MainActor
func chooseProjectFolder() -> String? {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = false
    panel.directoryURL = home
    guard panel.runModal() == .OK, let chosen = panel.url else { return nil }
    return nameFromHome(of: chosen, home: home)
}

/// The folder's path below the home folder, or nil if it is the home folder itself or lies outside it.
func nameFromHome(of folder: URL, home: URL) -> String? {
    let base = home.standardizedFileURL.path
    let path = folder.standardizedFileURL.path
    guard path.hasPrefix(base + "/") else { return nil }
    let name = String(path.dropFirst(base.count + 1))
    return name.isEmpty ? nil : name
}
