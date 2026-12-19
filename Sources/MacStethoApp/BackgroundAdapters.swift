import Foundation
import MacStethoCollector
import MacStethoScreens
import MacStethoSystem
import Synchronization

/// The free disk space at the last sample, which the alert's words need and the collector does not hand over.
final class LatestDisk: Sendable {
    private let value = Mutex<Int64?>(nil)

    func set(_ bytes: Int64?) {
        value.withLock { $0 = bytes }
    }

    func get() -> Int64? {
        value.withLock { $0 }
    }
}

/// The real sampler, which also notes the free disk space for the alert's words.
struct RememberingSampler: LightSampling {
    let base: SystemLightSampler
    let latest: LatestDisk

    func sample() async -> LightSample {
        let sample = await base.sample()
        latest.set(sample.diskFreeBytes)
        return sample
    }
}

/// Turns a problem into the words and picture of a notification and shows it.
struct AppAlertDelivery: AlertDelivering {
    let notifications: NotificationDelivery
    let latest: LatestDisk
    let moodFollows: @MainActor @Sendable () -> Bool

    func deliver(_ problem: Problem) async {
        let follows = await moodFollows()
        let message = AlertWords.message(for: problem, freeBytes: latest.get(), now: Date(), moodFollows: follows)
        let picture = await AlertPicture.file(moodName: message.moodName)
        await notifications.show(message, picture: picture)
    }
}

/// The login item, as the screens see it.
struct AppLogin: LoginControlling {
    private let item = LoginItem()

    var state: LoginState {
        switch item.status {
        case .enabled: .enabled
        case .off: .off
        case .needsApproval: .needsApproval
        }
    }

    func set(_ isOn: Bool) throws {
        if isOn { try item.register() } else { try item.unregister() }
    }
}

/// Notification permission, as the screens see it.
struct AppPermission: AlertPermissionControlling {
    let notifications: NotificationDelivery

    func current() async -> AlertPermission {
        Self.convert(await notifications.permission())
    }

    func request() async -> AlertPermission {
        Self.convert(await notifications.requestPermission())
    }

    private static func convert(_ permission: NotificationPermission) -> AlertPermission {
        switch permission {
        case .notAsked: .notAsked
        case .allowed: .allowed
        case .refused: .refused
        }
    }
}
