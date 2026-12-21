// Which of a set of notifications the phone can hold. Foundation only, so the Mac harness reads it.
import Foundation

/// A set sorted out: what waits, soonest first, and how many were left out, and why.
struct NotificationPlan {
    /// The ones to hand iOS, soonest first.
    let waiting: [Notifications.Planned]
    /// How many had a time that has passed.
    let past: Int
    /// How many came after the last one iOS has room for.
    let beyond: Int

    /// iOS keeps 64 of an app's waiting notifications.
    static let room = 64

    /// `set` sorted out at `now`, its times read in `zone`. One set for a time the clocks skip that
    /// night is shown when they have gone forward.
    init(_ set: [Notifications.Planned], now: Date, zone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let coming = set.compactMap { planned -> (at: Date, planned: Notifications.Planned)? in
            guard let at = calendar.date(from: Self.parts(planned)) else {
                fatalError("Roc sent a notification for no date: \(planned)")
            }
            return at > now ? (at, planned) : nil
        }.sorted { $0.at < $1.at }
        waiting = coming.prefix(Self.room).map(\.planned)
        past = set.count - coming.count
        beyond = coming.count - waiting.count
    }

    /// When `planned` shows, as iOS takes it: a Gregorian date, though the phone may show another
    /// calendar.
    static func parts(_ planned: Notifications.Planned) -> DateComponents {
        DateComponents(
            calendar: Calendar(identifier: .gregorian), year: Int(planned.year), month: Int(planned.month),
            day: Int(planned.day), hour: Int(planned.hour), minute: Int(planned.minute))
    }
}
