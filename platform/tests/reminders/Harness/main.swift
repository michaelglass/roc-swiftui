// The generic platform's notifications, driven through the reminders example: asked for, scheduled
// at launch and on each return, one set at a time in the order asked, and refused; which of a set
// the phone can hold; and nothing leaks.
import Foundation
import SwiftUI

var failures = 0

@MainActor
func check(_ what: String, _ ok: Bool, _ otherwise: @autoclosure () -> String = "") {
    if ok {
        print("ok \(what)")
    } else {
        print("FAIL \(what) \(otherwise())")
        failures += 1
    }
}

let roc = RocThread(stackSize: 8 << 20)

/// The app launched on `notifications`, before any answer.
@MainActor
func start(_ notifications: FakeNotifications) -> (TreeApp, Shown) {
    let shown = Shown()
    let app = TreeApp(
        services: Services(
            addressBook: FakeAddressBook(.denied), settings: FakeSettings(), fileImport: FakeFileImport(),
            storage: FakeStorage(), dates: FakeDates(), notifications: notifications),
        roc: roc, info: [:], draw: shown.apply)
    return (app, shown)
}

/// The person leaves the app and comes back.
@MainActor
func returned(_ app: TreeApp) async {
    for phase: ScenePhase in [.inactive, .background, .inactive, .active] { app.scene(phase) }
    await app.idle()
}

@MainActor
func run() async {
    let before = contacts_live_blocks()
    do {
        let phone = FakeNotifications(.notDetermined, answer: .allowed)
        let (app, shown) = start(phone)
        await app.idle()
        check(
            "a launch asks nothing of the person", phone.asks == 0 && shown.texts == ["Not asked", "Remind me"],
            "shows \(shown.texts)")
        app.event([1], "action")
        await app.idle()
        check(
            "allowed: the cards to come are scheduled, and the one past is not",
            phone.asks == 1 && phone.sets == [["Post Ada's card"]]
                && shown.texts == ["1 waiting, 1 past, 0 beyond"], "\(phone.sets), shows \(shown.texts)")
        await returned(app)
        check("a return schedules them again", phone.sets.count == 2, "\(phone.sets)")
        // Two sets asked at once, the first the slower.
        phone.delays = [50, 0]
        app.event([1], "text", Array("2027-02-01 09:00".utf8))
        app.event([1], "text", Array("2027-02-01 09:00\n2027-02-02 09:00".utf8))
        await app.idle()
        check("the newest set lands last", phone.sets.suffix(2).map(\.count) == [1, 2], "\(phone.sets)")
        phone.failure = "no room"
        await returned(app)
        check("a set iOS refuses says why", shown.texts == ["Failed: no room"], "shows \(shown.texts)")
        phone.access = .denied
        await returned(app)
        check("turned off in Settings: the app sees it", shown.texts == ["Notifications are off"], "\(shown.texts)")
    }
    do {
        let phone = FakeNotifications(.allowed)
        var app: TreeApp? = start(phone).0
        await app?.idle()
        phone.delays = [50]
        app?.event([1], "text", Array("2027-02-01 09:00".utf8))
        app = nil
        for _ in 0..<1000 where phone.sets.count < 2 { await Task.yield() }
        check("the app goes with a set in flight: it still lands", phone.sets.count == 2, "\(phone.sets)")
    }
    check("nothing leaks", contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")
    plans()
}

/// Which of a set the phone can hold.
@MainActor
func plans() {
    func planned(_ title: String, day: Int64, hour: Int64) -> Notifications.Planned {
        Notifications.Planned(body: "", day: day, hour: hour, minute: 30, month: 12, title: title, year: 2026)
    }
    // 2026-12-31 23:30 UTC, which is 18:30 in New York.
    let now = Date(timeIntervalSince1970: 1_798_759_800)
    let evening = [planned("20:30", day: 31, hour: 20), planned("19:30", day: 31, hour: 19)]
    let york = NotificationPlan(evening, now: now, zone: TimeZone(identifier: "America/New_York")!)
    let utc = NotificationPlan(evening, now: now, zone: TimeZone(identifier: "UTC")!)
    check(
        "times are the zone's own, soonest first",
        york.waiting.map(\.title) == ["19:30", "20:30"] && york.past == 0 && utc.waiting.isEmpty && utc.past == 2,
        "\(york), \(utc)")
    let exactly = NotificationPlan([planned("now", day: 31, hour: 23)], now: now, zone: TimeZone(identifier: "UTC")!)
    check("a time that is now has passed", exactly.past == 1 && exactly.waiting.isEmpty, "\(exactly)")
    let year = (0..<70).map { (place: Int) -> Notifications.Planned in
        let (month, day) = (Int64(place / 28 + 1), Int64(place % 28 + 1))
        return Notifications.Planned(
            body: "", day: day, hour: 9, minute: 0, month: month, title: "\(place)", year: 2027)
    }
    let full = NotificationPlan(year.reversed(), now: now, zone: TimeZone(identifier: "UTC")!)
    check(
        "the soonest 64 wait, and the rest are counted",
        full.waiting.map(\.title) == (0..<64).map(String.init) && full.beyond == 6 && full.past == 0,
        "\(full.waiting.count) waiting, \(full.beyond) beyond")
}

await run()
exit(failures == 0 ? 0 : 1)
