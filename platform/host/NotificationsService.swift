import Foundation

/// The phone's notifications as the generic host asks for them (`TreeApp.perform`): how access
/// stands, iOS's prompt, and the set to show. The live one is `LiveNotifications`; tests hand a
/// fake. `TreeApp` schedules one set at a time, in the order Roc asked, so a service need not
/// order them.
@MainActor
protocol NotificationsService {
    /// How access stands now. Shows no prompt.
    func status() async -> Notifications.Status
    /// iOS's prompt, then how access stands. iOS shows the prompt once per install.
    func ask() async -> Notifications.Status
    /// The time now.
    var now: Date { get }
    /// The time zone the phone is in.
    var zone: TimeZone { get }
    /// Has the phone show `waiting` (`NotificationPlan.room` at most, all to come), in place of the
    /// ones before. When it throws, none is left waiting.
    func replace(with waiting: [Notifications.Planned]) async throws
}

extension NotificationsService {
    /// Has the phone show what it can of `set`, in place of the set before, if the person allows it.
    func schedule(_ set: [Notifications.Planned]) async -> Notifications.Outcome {
        switch await status() {
        case .notDetermined: return .refused(.notDetermined)
        case .denied: return .refused(.denied)
        case .allowed: break
        }
        let plan = NotificationPlan(set, now: now, zone: zone)
        do {
            try await replace(with: plan.waiting)
        } catch {
            return .failed(error.localizedDescription)
        }
        return .scheduled(
            Notifications.Scheduled(
                beyond: UInt64(plan.beyond), past: UInt64(plan.past), waiting: UInt64(plan.waiting.count)))
    }
}
