import AppKit
import DiskSpaceCheck
import MacStethoHistory
import MacStethoScreens
import MacStethoSettings
import MacStethoSystem
import MacStethoUI
import MemoryCheck
import ProcessorCheck
import SwiftUI
import UniformTypeIdentifiers

/// Until there is a menu bar item, closing the window quits the app.
private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// The window kept up to date with the model.
private struct RootView: View {
    private static let permissionSettings = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"

    let model: ScanModel

    var body: some View {
        // Each minute, so "Checked 2 minutes ago" stays true.
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            WindowView(content: model.content(), send: send)
        }
        .preferredColorScheme(.dark)
        .task { await model.open() }
    }

    /// Does here what needs the Mac itself, and passes the rest to the model.
    private func send(_ command: Command) {
        switch command {
        case .allowAccess:
            if let url = URL(string: Self.permissionSettings) { NSWorkspace.shared.open(url) }
        case .copyReport:
            if let report = model.content().report { copy(report) }
        case .saveReport:
            // Taken before the panel opens, so what is saved is what was on screen.
            if let report = model.content().report { save(report) }
        case .showListFile:
            NSWorkspace.shared.activateFileViewerSelecting([IgnoreStore.defaultFile])
        default:
            model.send(command)
        }
    }

    private func copy(_ report: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
    }

    private func save(_ report: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "MacStetho health report.txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let file = panel.url else { return }
        do {
            try report.write(to: file, atomically: true, encoding: .utf8)
        } catch {
            let alert = NSAlert()
            alert.messageText = "I could not save the report."
            alert.runModal()
        }
    }
}

/// The app: the one place where the screens meet the code that reads the real Mac.
@main
struct MacStethoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = ScanModel(
        settings: { SettingsLoader(file: SettingsLoader.defaultFile).load(lastWorking: $0) },
        checks: {
            [
                DiskSpaceCheck(reader: SystemDiskSpaceReader(), limits: $0.diskSpace),
                ProcessorCheck(reader: SystemProcessSampler(), limits: $0.processor),
                MemoryCheck(reader: SystemMemoryReader(), limits: $0.memory),
            ]
        },
        machine: SystemMachineReader(),
        ignored: IgnoreStore(file: IgnoreStore.defaultFile),
        preferences: PreferenceStore(file: PreferenceStore.defaultFile),
        history: EncryptedHistoryFile(folder: EncryptedHistoryFile.defaultFolder, key: KeychainKey()))

    /// One window of a fixed size.
    var body: some Scene {
        Window("MacStetho", id: "main") {
            RootView(model: model)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About MacStetho") { model.send(.select(.about)) }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { model.send(.select(.settings)) }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}
