import AppKit
import MacStethoScreens
import MacStethoSettings
import MacStethoUI
import SwiftUI
import UniformTypeIdentifiers

/// Closing the window never quits the app: it keeps checking from the menu bar until the user quits it.
@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let windows = WindowCoordinator()
    private var launchedAtLogin = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let reason = event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
        launchedAtLogin = reason == AEKeyword(keyAELaunchedAsLogInItem)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        windows.start()
        Task { @MainActor in
            await BackgroundHost.shared.start()
            // Started by the login item: only the menu bar item should appear.
            if launchedAtLogin { windows.closeAll() }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// The history points held in memory are written before the app quits.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let background = BackgroundHost.shared.background else { return .terminateNow }
        Task { @MainActor in
            await background.flush()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

/// The window kept up to date with the model.
private struct RootView: View {
    private static let permissionSettings = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"

    let host: BackgroundHost

    var body: some View {
        // Each minute, so "Checked 2 minutes ago" stays true.
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            WindowView(content: host.scan.content(), send: send, chooseFolder: chooseProjectFolder)
        }
        .preferredColorScheme(.dark)
        .task { await host.scan.open() }
        .onChange(of: host.background?.closeWindowNow ?? false) { _, closeNow in
            guard closeNow else { return }
            for window in NSApp.windows where window.styleMask.contains(.titled) { window.close() }
        }
    }

    /// Does here what needs the Mac itself, and passes the rest on.
    private func send(_ command: Command) {
        switch command {
        case .allowAccess:
            if let url = URL(string: Self.permissionSettings) { NSWorkspace.shared.open(url) }
        case .copyReport:
            if let report = host.scan.content().report { copy(report) }
        case .saveReport:
            // Taken before the panel opens, so what is saved is what was on screen.
            if let report = host.scan.content().report { save(report) }
        case .showListFile:
            NSWorkspace.shared.activateFileViewerSelecting([IgnoreStore.defaultFile])
        default:
            host.windowSend(command)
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

/// The icon in the menu bar. It also hands the scene's `openWindow` to the host, which needs it to show the window.
private struct MenuBarIcon: View {
    let host: BackgroundHost
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        MenuIconView(mood: host.background?.panel().iconMood ?? .content, isGrey: host.background?.iconIsGrey ?? false)
            .onAppear { host.openWindow = { openWindow(id: "main") } }
    }
}

/// The panel under the menu bar icon.
private struct MenuBarPanel: View {
    let host: BackgroundHost

    var body: some View {
        if let background = host.background {
            MenuPanelView(content: background.panel(), send: host.panelSend)
                .onAppear { background.panelOpen = true }
                .onDisappear { background.panelOpen = false }
        } else {
            Text("Starting").padding()
        }
    }
}

/// The app: the one place where the screens meet the code that reads the real Mac.
@main
struct MacStethoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private let host = BackgroundHost.shared

    /// One window of a fixed size, and the menu bar item.
    var body: some Scene {
        Window("MacStetho", id: "main") {
            RootView(host: host)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About MacStetho") { host.scan.send(.select(.about)) }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { host.scan.send(.select(.settings)) }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }
        MenuBarExtra {
            MenuBarPanel(host: host)
        } label: {
            MenuBarIcon(host: host)
        }
        .menuBarExtraStyle(.window)
    }
}
