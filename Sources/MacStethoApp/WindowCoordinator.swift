import AppKit

/// Asks the first-close question before the window closes. Everything else a window's delegate does is passed on
/// to the delegate SwiftUI gave it.
@MainActor
final class CloseGuard: NSObject, NSWindowDelegate {
    private weak var original: (any NSWindowDelegate)?

    init(original: (any NSWindowDelegate)?) {
        self.original = original
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        BackgroundHost.shared.background?.requestClose() ?? true
    }

    override func responds(to selector: Selector?) -> Bool {
        super.responds(to: selector) || (selector.flatMap { original?.responds(to: $0) } ?? false)
    }

    override func forwardingTarget(for selector: Selector?) -> Any? {
        original
    }
}

/// Follows the app's windows: the Dock icon is there only while one is open, the screens are told, and closing the
/// window asks its one-time question first. The menu bar panel is not a titled window, so it is left out.
@MainActor
final class WindowCoordinator {
    private var guards: [ObjectIdentifier: CloseGuard] = [:]
    private var tokens: [any NSObjectProtocol] = []

    func start() {
        let center = NotificationCenter.default
        tokens.append(
            center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
                guard let window = note.object as? NSWindow else { return }
                MainActor.assumeIsolated { self.opened(window) }
            })
        tokens.append(
            center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { note in
                guard let window = note.object as? NSWindow else { return }
                MainActor.assumeIsolated { self.closed(window) }
            })
    }

    /// Closes every window, as when the app was started by the login item and nothing should appear.
    func closeAll() {
        for window in NSApp.windows where window.styleMask.contains(.titled) { window.close() }
    }

    private func opened(_ window: NSWindow) {
        guard window.styleMask.contains(.titled) else { return }
        NSApp.setActivationPolicy(.regular)
        if guards[ObjectIdentifier(window)] == nil {
            let closeGuard = CloseGuard(original: window.delegate)
            guards[ObjectIdentifier(window)] = closeGuard
            window.delegate = closeGuard
        }
        BackgroundHost.shared.background?.windowOpened()
    }

    private func closed(_ window: NSWindow) {
        guard window.styleMask.contains(.titled) else { return }
        guards[ObjectIdentifier(window)] = nil
        BackgroundHost.shared.background?.windowClosed()
        let others = NSApp.windows.contains { $0 !== window && $0.styleMask.contains(.titled) && $0.isVisible }
        if !others { NSApp.setActivationPolicy(.accessory) }
    }
}
