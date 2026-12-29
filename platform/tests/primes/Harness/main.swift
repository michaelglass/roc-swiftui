// Background work, driven through the primes example: turns go on while it runs, its answer is
// heard, an app that goes leaves nothing behind, and work not begun by then never runs.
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

/// Waits until `workers`, of one thread, has run every job it was given before this.
func drained(_ workers: RocWorkers) async {
    await withCheckedContinuation { done in workers.run { done.resume() } }
}

@MainActor
func run() async {
    let before = contacts_live_blocks()
    let workers = RocWorkers(stackSize: 8 << 20, limit: 1)
    let clock = ContinuousClock()
    do {
        let shown = Shown()
        let app = RocApp(services: .fake(), roc: roc, workers: workers, info: [:], draw: shown.apply)
        let start = clock.now
        app.event([3], "action")
        let asked = clock.now - start
        var slowest = Duration.zero
        for _ in 0..<20 { slowest = max(slowest, clock.measure { app.event([1], "action") }) }
        check(
            "taps go on while Roc works",
            shown.texts == ["20 taps", "Tap", "Counting", "Count primes"], "shows \(shown.texts)")
        await app.idle()
        let took = clock.now - start
        check(
            "the answer is heard, and the taps are kept",
            shown.texts == ["20 taps", "Tap", "78498 primes", "Count primes"], "shows \(shown.texts)")
        check(
            "no turn waits for the work", max(asked, slowest) < took / 2,
            "asked in \(asked), slowest tap \(slowest), work \(took)")
        print("   asked in \(asked), slowest tap \(slowest), work \(took)")
    }
    check("nothing leaks", contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")

    var gone: Duration = .zero
    do {
        // One worker: the first count runs, and the rest wait their turn.
        let app = RocApp(services: .fake(), roc: roc, workers: workers, info: [:]) { _ in }
        for _ in 0..<40 { app.event([3], "action") }
        gone = clock.measure {}
    }
    gone += await clock.measure { await drained(workers) }
    var one: Duration = .zero
    do {
        let app = RocApp(services: .fake(), roc: roc, workers: workers, info: [:]) { _ in }
        app.event([3], "action")
        one = await clock.measure { await app.idle() }
    }
    check("work not begun when the app goes never runs", gone < one * 10, "40 took \(gone), one takes \(one)")
    check(
        "an app gone mid-work leaks nothing", contacts_live_blocks() == before,
        "\(contacts_live_blocks() - before) blocks live")
}

await run()
exit(failures == 0 ? 0 : 1)
