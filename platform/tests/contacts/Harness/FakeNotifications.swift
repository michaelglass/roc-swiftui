// The phone's notifications for tests: access as the test sets it, iOS's prompt answered as the
// test says, and each set the phone was handed.
import Foundation

@MainActor
final class FakeNotifications: NotificationsService {
    /// Access now.
    var access: Notifications.Status
    /// What the person answers iOS's prompt.
    let answer: Notifications.Status
    /// When the test says it is: 2026-12-31 23:30, in UTC.
    let now = Date(timeIntervalSince1970: 1_798_759_800)
    let zone = TimeZone(identifier: "UTC")!
    /// Why scheduling fails, when it does.
    var failure: String?
    /// How many turns of the main actor the next sets take, one each; then none.
    var delays: [Int] = []
    private(set) var asks = 0
    /// The sets being taken now, and the most there were at once.
    private(set) var taking = 0
    private(set) var most = 0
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

    func replace(with waiting: [Notifications.Planned]) async throws {
        taking += 1
        most = max(most, taking)
        defer { taking -= 1 }
        let delay = delays.isEmpty ? 0 : delays.removeFirst()
        for _ in 0..<delay { await Task.yield() }
        if let failure { throw Refusal(errorDescription: failure) }
        sets.append(waiting.map(\.title))
    }

    /// Why the phone would not take a set.
    private struct Refusal: LocalizedError {
        let errorDescription: String?
    }
}
