import Foundation
import MacStethoCollector
import Synchronization
import UserNotifications

/// Whether macOS lets the app show notifications.
public enum NotificationPermission: Equatable, Sendable {
    /// The user has not been asked.
    case notAsked
    /// Notifications are allowed.
    case allowed
    /// The user, or an administrator, refused them.
    case refused
}

/// Shows alerts as macOS notifications. macOS draws them and follows Do Not Disturb and Focus. They have no
/// buttons, the standard sound, and carry only the problem's id. Checked by hand, never by tests.
public final class NotificationDelivery: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    private let opened = Mutex<(@Sendable (String) -> Void)?>(nil)

    /// A delivery that shows notifications and hears when one is clicked.
    override public init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    /// Calls this with the problem's id when the user clicks a notification.
    public func onOpen(_ handler: @escaping @Sendable (String) -> Void) {
        opened.withLock { $0 = handler }
    }

    /// Whether notifications are allowed now.
    public func permission() async -> NotificationPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .refused
        default: .allowed
        }
    }

    /// Asks macOS to allow notifications. Call it only after the user said yes in the app.
    public func requestPermission() async -> NotificationPermission {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    /// Shows one alert, with the doctor's picture if one is given. A refusal by macOS shows nothing, and the
    /// problem stays in the menu bar and the app.
    public func show(_ message: AlertMessage, picture: URL? = nil) async {
        let content = UNMutableNotificationContent()
        content.title = message.title
        content.body = message.text
        content.sound = .default
        content.userInfo = ["id": message.id]
        if let picture, let attachment = try? UNNotificationAttachment(identifier: "doctor", url: picture) {
            content.attachments = [attachment]
        }
        let request = UNNotificationRequest(identifier: message.id, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    /// A notification shows even while the app is in front.
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    /// A click opens the app at that problem.
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard let id = response.notification.request.content.userInfo["id"] as? String else { return }
        opened.withLock { $0 }?(id)
    }
}
