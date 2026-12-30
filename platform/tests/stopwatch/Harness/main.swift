// A clock the app subscribes to, driven through the stopwatch example: it goes only while the model asks for
// it, starts anew, keeps the time however long a turn takes, and is gone with the app.
import Foundation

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
        let shown = Shown()
        let app = RocApp(services: Services(), roc: roc, info: [:], draw: shown.apply, move: shown.move)
        /// The tenths shown.
        func tenths() -> Int { Int((shown.texts.first ?? "").replacing(".", with: "")) ?? -1 }
        /// Lets the clock go on until `count` tenths show, or ten seconds have passed.
        func until(_ count: Int) async {
            for _ in 0..<2000 where tenths() < count { try? await Task.sleep(for: .milliseconds(5)) }
        }
        try? await Task.sleep(for: .milliseconds(250))
        check("no clock before it is asked for", tenths() == 0, "\(shown.texts)")
        let clock = ContinuousClock()
        let start = clock.now
        app.event([1], "action")
        await until(5)
        let took = clock.now - start
        check(
            "five tenths take half a second or more", tenths() >= 5 && took >= .milliseconds(495),
            "\(tenths()) in \(took)")
        app.event([1], "action")
        let stopped = tenths()
        try? await Task.sleep(for: .milliseconds(250))
        check("stopped, it counts no more", tenths() == stopped, "\(stopped), then \(tenths())")
        app.event([1], "action")
        await until(stopped + 2)
        check("started again, it goes on from there", tenths() >= stopped + 2, "\(shown.texts)")
        await app.idle()
        check("a clock going is no answer awaited", true)
    }
    try? await Task.sleep(for: .milliseconds(150))
    check(
        "nothing leaks, an app gone with its clock going included", contacts_live_blocks() == before,
        "\(contacts_live_blocks() - before) blocks live")
}

await run()
exit(failures == 0 ? 0 : 1)
