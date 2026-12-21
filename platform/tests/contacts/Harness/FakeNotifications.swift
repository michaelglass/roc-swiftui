// The phone's notifications for tests: access as the test sets it, iOS's prompt answered as the
// test says, and each set scheduled, sorted out as the live service does.
import Foundation

@MainActor
final class FakeNotifications: NotificationsService {
    /// Access now.
    var access: Notifications.Status
    /// What the person answers iOS's prompt.
    let answer: Notifications.Status
    /// When the test says it is, in UTC.
    var now = Date(timeIntervalSince1970: 1_798_759_800)
    /// Why scheduling fails, when it does.
    var failure: String?
    /// How many turns of the main actor the next sets take, one each; then none.
    var delays: [Int] = []
    private(set) var asks = 0
    /// Each set the phone took, in order: the titles that wait.
    private(set) var sets: [[String]] = []

    init(_ access: Notifications.Status = .denied, answer: Notifications.Status = .denied) {
        self.access = access
        self.answer = answer
    }

    func status() async -> Notifications.Status { access }

    func ask() async -> Notifications.Status {
        asks += 1
        if access == .notDetermined { access = answer }
        return access
    }

    func schedule(_ set: [Notifications.Planned]) async -> Notifications.Outcome {
        let delay = delays.isEmpty ? 0 : delays.removeFirst()
        for _ in 0..<delay { await Task.yield() }
        if let failure { return .failed(failure) }
        switch access {
        case .notDetermined: return .refused(.notDetermined)
        case .denied: return .refused(.denied)
        case .allowed: break
        }
        let plan = NotificationPlan(set, now: now, zone: TimeZone(identifier: "UTC")!)
        sets.append(plan.waiting.map(\.title))
        return .scheduled(
            Notifications.Scheduled(
                beyond: UInt64(plan.beyond), past: UInt64(plan.past), waiting: UInt64(plan.waiting.count)))
    }
}
