import Foundation

// The memo's tests. Each pins a platform
// mistake, and mistakes/run.sh writes each mistake into a scratch copy and checks that its test
// fails there. A test that pins a mistake the debug checks would also stop runs `trusting`, so
// that the test itself, not the check, is what fails.

@MainActor func testHoldsItsInput() {
    let app = Fixture(checks: .trusting)
    app.show()
    app.setInPlace(index: 0, to: 7)  // List.set on a list the model holds alone
    XCTAssertEqual(app.drawnSum, app.expectedSum)
    app.hide()
    app.setInPlace(index: 1, to: 9)
    app.show()
    XCTAssertEqual(app.drawnSum, app.expectedSum)  // TestAlloc reuses a freed block at once
}

// An input record of a number, a tag, a small and a large Str, a List, a Box.
@MainActor func testComparesTheWholeInput() {
    for field in WideInput.fields {
        let app = WideFixture(checks: .trusting)
        app.show()
        app.move(field)
        XCTAssertEqual(app.lastMoved, .moved, field.name)
    }
}

@MainActor func testMadeWhenMovedKeptOtherwise() {  // 3, 10 (10 alone: testLeavingKeepsTheData)
    // Trusting: a debug build's check makes the data again on every kept turn, which is not a make.
    let app = Fixture(checks: .trusting)
    let makes = [app.show, app.pick, app.hide, app.changeBehind, app.show, app.show].map { step in
        _ = step()
        return app.makesSinceLast()
    }
    XCTAssertEqual(makes, [1, 0, 0, 0, 1, 0])
}

/// What changed while the screen was behind is drawn when it shows: the slot moves only on a
/// showing turn, with the data made from what it holds.
@MainActor func testAChangeBehindIsDrawnOnShowing() {
    let app = Fixture(checks: .trusting)
    app.show()
    app.hide()
    app.changeBehind()
    app.show()
    XCTAssertEqual(app.drawnSum, app.expectedSum)
}

/// Leaving the screen keeps its data: shown again, nothing moved, nothing is made.
@MainActor func testLeavingKeepsTheData() {  // 10
    let app = Fixture(checks: .trusting)
    app.show()
    _ = app.makesSinceLast()
    app.hide()
    app.show()
    XCTAssertEqual(app.makesSinceLast(), 0)
}

@MainActor func testTheDebugCheckStops() {
    XCTAssertCrashes(message: "memo sum: its input's memory did not move, but what it makes did") {
        Fixture(telling: .sameAlways).show().changeFront().show()
    }
}

@MainActor func testAnAllocatingSelectorStops() {
    XCTAssertCrashes(message: "memo mapped: its selector builds a new value each turn") { MappingFixture().show() }
}

@MainActor func testTheViewIsHandedTheData() {
    let app = Fixture()
    app.show()
    XCTAssertEqual(app.view, Roc.fixtureViewOf(app.expectedSum))
}

/// Debug check 3: a turn told `moved` that made what was kept is counted against the memo, and
/// one that made something new is not.
@MainActor func testARemakeOfTheSameDataIsCounted() {
    let app = Fixture()
    app.show()
    app.setInPlace(index: 0, to: 1)  // a new list, as the old is held: the same sum
    XCTAssertEqual(MemoChecks.wastedRemakes["sum"], 1)
    app.setInPlace(index: 0, to: 5)
    XCTAssertEqual(MemoChecks.wastedRemakes["sum"], 1)
}

// ── The fixture's hosts ───────────────────────────────────────────────────────────────────

/// Which memo draws the sum screen.
enum SumMemo {
    /// `sum`: the list, picked.
    case sum
    /// `mapped`: the list, mapped (a new one each turn).
    case mapped

    /// The memo's name, as the platform entry that owns it names it.
    var name: String {
        switch self {
        case .sum: "sum"
        case .mapped: "mapped"
        }
    }

    /// The memo's input from the screen `held`, lent: `showing` it only while the screen shows.
    func input(_ held: borrowing RocOpaqueBox) -> RocOwned<SumInput> {
        switch self {
        case .sum: Roc.sumMemoInputOwned(lending: held)
        case .mapped: Roc.mappedMemoInputOwned(lending: held)
        }
    }

    /// A showing turn by this memo.
    func turn(_ held: UnsafeMutableRawPointer, _ moved: Memo.Moved) -> SumTurned {
        switch self {
        case .sum: Roc.sumTurn(held, moved)
        case .mapped: Roc.mappedTurn(held, moved)
        }
    }
}

/// Whether the fixture's Roc runs the debug checks (fixed at start).
enum Checks {
    case debug
    case trusting

    func of(memo name: String) -> Memo.Checking {
        switch self {
        case .debug: .checking(name)
        case .trusting: .trusting
        }
    }
}

/// What a turn tells Roc about the input.
enum Telling {
    /// What the slot found.
    case asFound
    /// `same`, whatever moved: a platform that told it wrongly, for the debug check to stop.
    case sameAlways
}

/// The sum screen's host: its state held as an opaque box, its memo's input in a `MemoSlot`,
/// as a screen's host in the app holds them. Each step sends the screen an event and then
/// turns: while the screen shows, the input is asked for (the box lent), the slot answers, and
/// Roc keeps or makes the data and draws.
@MainActor
class Fixture {
    private let memo: SumMemo
    private let telling: Telling
    private var held: RocOpaqueBox
    private var slot = MemoSlot<Items>()
    /// The view last drawn, or none before the first showing.
    private(set) var view: Screens.Drawn?
    /// What the model's list is, kept beside it: the sum the screen must draw.
    private var items: [UInt64] = [1, 2, 3]
    private var dbgsSeen = dbgs

    init(memo: SumMemo = .sum, checks: Checks = .debug, telling: Telling = .asFound) {
        self.memo = memo
        self.telling = telling
        held = RocOpaqueBox(taking: Roc.sumStart(checks.of(memo: memo.name), items))
    }

    isolated deinit { Roc.sumDrop(held.pointer) }

    var expectedSum: UInt64 { items.reduce(0, +) }
    var drawnSum: UInt64? { view?.total }

    /// How many times `made` ran since the last call.
    func makesSinceLast() -> Int {
        defer { dbgsSeen = dbgs }
        return dbgs - dbgsSeen
    }

    @discardableResult func show() -> Fixture { step(.show) }
    @discardableResult func hide() -> Fixture { step(.hide) }
    /// A pick: what the screen shows changes, its memo's input does not.
    @discardableResult func pick() -> Fixture { step(.pick) }

    /// The list's element at `index` set in place (`List.set`, the list held by the model alone).
    @discardableResult func setInPlace(index: Int, to value: UInt64) -> Fixture {
        items[index] = value
        return step(.setAt(index: UInt64(index), value: value))
    }

    /// The input moved while the screen shows.
    @discardableResult func changeFront() -> Fixture { push() }
    /// The input moved while the screen is behind.
    @discardableResult func changeBehind() -> Fixture { push() }

    private func push() -> Fixture {
        items.append(10)
        return step(.push(10))
    }

    private func step(_ event: Screens.Event) -> Fixture {
        held = RocOpaqueBox(taking: Roc.sumEvent(held.pointer, event))
        turn()
        return self
    }

    private func turn() {
        let shown = MemoChecks.selected(memo: memo.name) { memo.input(held) }
        switch shown.cases() {
        case .behind: return  // no input: the slot is untouched, nothing made or drawn
        case .showing(let items):
            let step = memo.turn(held.pointer, told(slot.next(items)))
            held = step.held
            view = step.drawn
            switch step.turned {
            case .wasted: MemoChecks.wasted(memo: memo.name)
            case .kept, .made, .unchecked: break
            }
        }
    }

    private func told(_ found: Memo.Moved) -> Memo.Moved {
        switch (telling, found) {
        case (.sameAlways, _), (.asFound, .same): .same
        case (.asFound, .moved): .moved
        }
    }
}

/// The sum screen drawn by `mapped`, whose selector maps the list.
@MainActor
final class MappingFixture: Fixture {
    init() { super.init(memo: .mapped) }
}

/// One field of `WideInput`, moved alone by `Screens.wide_moved` (its index there).
struct WideField {
    let name: String
    let index: UInt8
}

extension WideInput {
    /// Every field of the input, in field-name order. The C struct's members must be exactly
    /// these, so a field added to `WideInput` and not moved here fails the test.
    static var fields: [WideField] {
        let fields = ["boxed", "items", "large", "n", "small", "tag"].enumerated().map {
            WideField(name: $0.element, index: UInt8($0.offset))
        }
        let members = Mirror(reflecting: Roc_WideInput()).children.compactMap(\.label).filter { !$0.hasPrefix("_pad") }
        guard members.sorted() == fields.map(\.name) else {
            failed("WideInput.fields is \(fields.map(\.name)), the C struct's members \(members)")
        }
        return fields
    }
}

/// The wide screen's host: always shown, its input a record of every shape.
@MainActor
final class WideFixture {
    private var held: RocOpaqueBox
    private var slot = MemoSlot<WideInput>()
    /// What the slot found on the last turn, or none before it.
    private(set) var lastMoved: Memo.Moved?

    init(checks: Checks = .debug) {
        held = RocOpaqueBox(taking: Roc.wideStart(checks.of(memo: "wide")))
    }

    isolated deinit { Roc.wideDrop(held.pointer) }

    func show() { turn() }

    /// `field` moved alone, then a turn.
    func move(_ field: WideField) {
        held = RocOpaqueBox(taking: Roc.wideMove(held.pointer, field.index))
        turn()
    }

    private func turn() {
        let input = MemoChecks.selected(memo: "wide") { Roc.wideInputOwned(lending: held) }
        let found = slot.next(input)
        lastMoved = found
        let moved: Memo.Moved =
            switch found {
            case .same: .same
            case .moved: .moved
            }
        held = RocOpaqueBox(taking: Roc.wideTurn(held.pointer, moved))
    }
}

// ── Assertions ────────────────────────────────────────────────────────────────────────────

// swift-format-ignore: AlwaysUseLowerCamelCase
// (XCTest's name: the tests read as XCTest's would.)
func XCTAssertEqual<T: Equatable>(
    _ got: T, _ want: T, _ label: String = "", file: StaticString = #file, line: UInt = #line
) {
    guard got == want else { failed("\(file):\(line) \(label): got \(got), want \(want)") }
}

/// `step` must stop the app with a message holding `message`. Run in a child process (this
/// harness, `--crash-test <the test>`), where the step runs and stops the child.
// swift-format-ignore: AlwaysUseLowerCamelCase
@MainActor func XCTAssertCrashes(message: String, file: StaticString = #file, line: UInt = #line, _ step: () -> Void) {
    switch running {
    case .crashTest:
        step()
    case .test(let name):
        let child = Process()
        child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
        child.arguments = ["--crash-test", name]
        let out = Pipe()
        child.standardOutput = out
        child.standardError = out
        do { try child.run() } catch { failed("\(file):\(line) could not run the child: \(error)") }
        let said = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        child.waitUntilExit()
        guard child.terminationReason == .uncaughtSignal else {
            failed("\(file):\(line) the step did not stop (exit \(child.terminationStatus)): \(said)")
        }
        guard said.contains(message) else {
            failed("\(file):\(line) the step stopped, not with \"\(message)\": \(said)")
        }
    }
}
