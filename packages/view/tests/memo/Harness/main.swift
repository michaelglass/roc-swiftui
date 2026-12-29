import Foundation

// The memo fixture's test runner. `harness <test>` runs one test and prints `ok <test>`, or
// prints `FAIL …` and exits 1; `harness --list` lists them. A test that expects the app to stop
// (`XCTAssertCrashes`) runs itself again in a child process, `harness --crash-test <test>`, where
// the step runs for real and the child's output is read for the stop's message.

/// The tests, in the order `run.sh` runs them.
let tests: [(name: String, run: @MainActor () -> Void)] = [
    ("testHoldsItsInput", testHoldsItsInput),
    ("testComparesTheWholeInput", testComparesTheWholeInput),
    ("testMadeWhenMovedKeptOtherwise", testMadeWhenMovedKeptOtherwise),
    ("testAChangeBehindIsDrawnOnShowing", testAChangeBehindIsDrawnOnShowing),
    ("testLeavingKeepsTheData", testLeavingKeepsTheData),
    ("testTheDebugCheckStops", testTheDebugCheckStops),
    ("testAnAllocatingSelectorStops", testAnAllocatingSelectorStops),
    ("testTheViewIsHandedTheData", testTheViewIsHandedTheData),
    ("testARemakeOfTheSameDataIsCounted", testARemakeOfTheSameDataIsCounted),
]

/// How this process runs its test.
enum Running {
    /// The test itself: a step that must stop is run in a child.
    case test(String)
    /// The child: the step that must stop runs here, and stops the process.
    case crashTest(String)
}

/// Parses the arguments once: what to run.
@MainActor func parsedArguments(_ arguments: [String]) -> (Running, (@MainActor () -> Void)) {
    func named(_ name: String) -> @MainActor () -> Void {
        guard let test = tests.first(where: { $0.name == name }) else { failed("no test named \(name)") }
        return test.run
    }
    switch arguments.dropFirst().first {
    case "--list":
        for test in tests { print(test.name) }
        exit(0)
    case "--crash-test":
        guard arguments.count == 3 else { failed("usage: harness --crash-test <test>") }
        return (.crashTest(arguments[2]), named(arguments[2]))
    case .some(let name) where arguments.count == 2:
        return (.test(name), named(name))
    default:
        failed("usage: harness <test> | --list | --crash-test <test>")
    }
}

func failed(_ message: String) -> Never {
    print("FAIL \(message)")
    exit(1)
}

@_silgen_name("test_alloc_live") func testAllocLive() -> Int

let (mode, test) = parsedArguments(CommandLine.arguments)
running = mode
test()
// Every fixture the test made has gone, its slot with it: nothing Roc allocated is still held.
guard testAllocLive() == 0 else {
    failed("leak: \(testAllocLive()) blocks still held after \(CommandLine.arguments[1])")
}
switch mode {
case .test(let name): print("ok \(name)")
case .crashTest(let name): failed("\(name): the step that must stop returned")
}
