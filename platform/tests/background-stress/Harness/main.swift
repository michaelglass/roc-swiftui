// Many jobs on several threads, each reading words the turns change meanwhile and handing back a
// list of its own: every one reads the words as they were when asked, and every block is given back.
import Foundation

let roc = RocThread(stackSize: 8 << 20)

@MainActor
func run() async -> Bool {
    let before = contacts_live_blocks()
    let rounds = 1000
    var words: [String] = []
    do {
        let shown = Shown()
        let app = RocApp(
            services: Services(), roc: roc, workers: RocWorkers(stackSize: 8 << 20, limit: 4), info: [:],
            draw: shown.apply, move: shown.move)
        for round in 0..<rounds {
            app.event([0], "action")
            // Answers are heard between turns, so they and the jobs overlap.
            if round % 5 == 0 { await Task.yield() }
        }
        await app.idle()
        words = shown.texts
    }
    let leaked = contacts_live_blocks() - before
    let ok = words == ["Go", "\(rounds * 3) right, 0 wrong", "201 words"] && leaked == 0
    print(
        ok
            ? "ok \(rounds * 3) jobs shared the model with \(rounds) turns"
            : "FAIL shows \(words), \(leaked) blocks live")
    return ok
}

exit(await run() ? 0 : 1)
