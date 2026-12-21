// The phone's notifications through Apple's UserNotifications framework. No Info.plist key: iOS's
// prompt has words of its own.
import Foundation
import UserNotifications

/// Notifications through Apple's UserNotifications framework. It is the notification centre's
/// delegate, so one whose time comes while the app is open shows too: iOS would drop it unseen.
@MainActor
final class LiveNotifications: NSObject, NotificationsService, UNUserNotificationCenterDelegate {
    /// Takes the notification centre's delegate.
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    /// How access stands now.
    func status() async -> Notifications.Status {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        case .authorized, .provisional, .ephemeral: .allowed
        @unknown default: .denied
        }
    }

    /// iOS's prompt, for banners and sounds, then how access stands.
    func ask() async -> Notifications.Status {
        // It throws when the person said no; the status says so.
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return await status()
    }

    /// Hands iOS the soonest of `set`, each in the place of one before it, then takes away the ones
    /// before that are left. If iOS refuses one, none is left waiting, rather than half of each set.
    func schedule(_ set: [Notifications.Planned]) async -> Notifications.Outcome {
        switch await status() {
        case .notDetermined: return .refused(.notDetermined)
        case .denied: return .refused(.denied)
        case .allowed: break
        }
        let plan = NotificationPlan(set, now: Date(), zone: .autoupdatingCurrent)
        let center = UNUserNotificationCenter.current()
        do {
            for (place, planned) in plan.waiting.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = planned.title
                content.body = planned.body
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: NotificationPlan.parts(planned), repeats: false)
                try await center.add(
                    UNNotificationRequest(identifier: Self.place(place), content: content, trigger: trigger))
            }
        } catch {
            center.removePendingNotificationRequests(withIdentifiers: (0..<NotificationPlan.room).map(Self.place))
            return .failed(error.localizedDescription)
        }
        center.removePendingNotificationRequests(
            withIdentifiers: (plan.waiting.count..<NotificationPlan.room).map(Self.place))
        return .scheduled(
            Notifications.Scheduled(
                beyond: UInt64(plan.beyond), past: UInt64(plan.past), waiting: UInt64(plan.waiting.count)))
    }

    /// The identifier of the set's notification at `place`: only these are the set's, so a
    /// notification the app's own Swift schedules is left alone.
    private static func place(_ place: Int) -> String { "roc-\(place)" }

    /// One whose time came while the app is open: shown as any other.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
