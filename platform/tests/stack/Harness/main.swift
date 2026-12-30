// The stack budget. With no arguments, this runs itself once for each case, as a crash ends a process;
// with an event and a depth, it is a case.
import Foundation

@MainActor
func dive(_ event: String, _ levels: String) async {
    let shown = Shown()
    let app = RocApp(
        services: Services(), roc: RocThread(stackSize: 8 << 20), info: [:], draw: shown.apply, move: shown.move)
    app.event([], event, Array(levels.utf8))
    await app.idle()
    // A worker checks its stack after it has answered.
    if event == "behind" { try? await Task.sleep(for: .milliseconds(200)) }
    print("went \(shown.texts[0])")
}

/// What a case printed, and whether it ended well.
func ran(_ event: String, _ levels: Int) throws -> (said: String, well: Bool) {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = Bundle.main.executableURL
    process.arguments = [event, "\(levels)"]
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    let said = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    return (said, process.terminationReason == .exit && process.terminationStatus == 0)
}

/// How much of its stack a thread that has done little has used, and what it costs to ask.
nonisolated func used() -> (bytes: Int, cost: Duration) {
    let cost = ContinuousClock().measure { for _ in 0..<1000 { _ = view_stack_used() } } / 1000
    return (view_stack_used(), cost)
}

if CommandLine.arguments.count == 3 {
    await dive(CommandLine.arguments[1], CommandLine.arguments[2])
    exit(0)
}

// A level of the fixture takes a few hundred bytes at most: these are far within the budget, past it, and past the stack.
var failures = 0

let measured = RocThread(stackSize: 8 << 20).run(used)
let small = measured.bytes > 0 && measured.bytes < 256 << 10 && measured.cost < .milliseconds(1)
print("\(small ? "ok" : "FAIL") a thread hardly used says so, asked in \(measured.cost): \(measured.bytes >> 10) KB")
if !small { failures += 1 }
for event in ["turn", "behind"] {
    for (levels, expected, well) in [
        (1_000, "went 1000", true), (30_000, "KB of stack, and may use 4096 KB", false),
        (100_000_000, "Roc ran out of stack", false),
    ] {
        let got = try ran(event, levels)
        let ok = got.said.contains(expected) && got.well == well
        print("\(ok ? "ok" : "FAIL") \(event), \(levels) deep: \(expected)\(ok ? "" : ", said \(got)")")
        if !ok { failures += 1 }
    }
}
exit(failures == 0 ? 0 : 1)
