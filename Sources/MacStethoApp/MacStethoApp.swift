import AppKit
import DiskSpaceCheck
import MacStethoScreens
import MacStethoSettings
import MacStethoSystem
import MacStethoUI
import SwiftUI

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

    private func send(_ command: Command) {
        guard command == .allowAccess else {
            model.send(command)
            return
        }
        if let url = URL(string: Self.permissionSettings) { NSWorkspace.shared.open(url) }
    }
}

/// The app: the one place where the screens meet the code that reads the real Mac.
@main
struct MacStethoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = ScanModel(
        settings: { SettingsLoader(file: SettingsLoader.defaultFile).load(lastWorking: $0) },
        checks: { [DiskSpaceCheck(reader: SystemDiskSpaceReader(), limits: $0.diskSpace)] },
        machine: SystemMachineReader())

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
