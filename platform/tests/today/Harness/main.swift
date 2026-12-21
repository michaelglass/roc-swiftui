// The generic platform's dates and its return to the foreground, driven through the today example:
// the date asked for at launch and on each return, and the live date in its time zone; and
// nothing leaks.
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

@MainActor
func run() async {
    let before = contacts_live_blocks()
    do {
        let dates = FakeDates()
        let shown = Shown()
        let app = TreeApp(
            services: Services(
                addressBook: FakeAddressBook(.denied), settings: FakeSettings(), fileImport: FakeFileImport(),
                storage: FakeStorage(), dates: dates, notifications: FakeNotifications()),
            roc: roc, info: [:], draw: shown.apply)
        // SwiftUI says a scene is active as it launches: no return.
        app.scene(.active)
        await app.idle()
        check(
            "a launch asks once, and is no return",
            dates.asks == 1 && shown.texts == ["2026-12-31"], "asked \(dates.asks), shows \(shown.texts)")
        dates.parts = Dates.Parts(day: 1, month: 1, year: 2027)
        app.scene(.inactive)
        app.scene(.active)
        await app.idle()
        check("a glance at Notification Centre is no return", dates.asks == 1, "asked \(dates.asks)")
        for phase: ScenePhase in [.inactive, .background, .inactive, .active] { app.scene(phase) }
        await app.idle()
        check(
            "back from the background: asked again, once, and the new day shows",
            dates.asks == 2 && shown.texts == ["2027-1-1"], "asked \(dates.asks), shows \(shown.texts)")
    }
    check("nothing leaks", contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")

    // 2026-12-31 23:30 UTC.
    let instant = Date(timeIntervalSince1970: 1_798_759_800)
    func day(_ zone: String) -> [Int64] {
        let parts = LiveDates.parts(of: instant, in: TimeZone(identifier: zone)!)
        return [parts.year, parts.month, parts.day]
    }
    check(
        "one instant is two dates, by the time zone",
        day("UTC") == [2026, 12, 31] && day("Europe/Berlin") == [2027, 1, 1]
            && day("America/New_York") == [2026, 12, 31],
        "\(day("UTC")) \(day("Europe/Berlin"))")
}

await run()
exit(failures == 0 ? 0 : 1)
