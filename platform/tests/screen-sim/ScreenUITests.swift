// Focus, scrolls and the keyboard moved by Roc (packages/ui/host/ScreenMoves.swift), and a list of
// ten thousand rows (RocLongList.swift), by a finger on a simulator made for the run (run.sh).
import XCTest

final class ScreenUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launched() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["add"].waitForExistence(timeout: 30), app.debugDescription)
        return app
    }

    /// Waits until `element` can be tapped, or cannot.
    @MainActor
    private func wait(_ element: XCUIElement, hittable: Bool, line: UInt = #line) {
        let state = expectation(for: NSPredicate(format: "isHittable == %d", hittable), evaluatedWith: element)
        XCTAssertEqual(XCTWaiter.wait(for: [state], timeout: 5), .completed, line: line)
    }

    /// A field that comes with the turn takes focus: what is typed lands in it with no tap on it. Then
    /// the keyboard goes when Roc says, and comes back when asked again.
    @MainActor
    func testFocus() {
        let app = launched()
        app.buttons["add"].tap()
        let note = app.descendants(matching: .any)["note"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: note)
        XCTAssertEqual(XCTWaiter.wait(for: [focused], timeout: 5), .completed)
        note.typeText("hello")
        XCTAssertEqual(note.value as? String, "hello")
        app.buttons["done"].tap()
        let gone = expectation(for: NSPredicate(format: "hasKeyboardFocus == false"), evaluatedWith: note)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 5), .completed)
        app.buttons["add"].tap()
        let again = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: note)
        XCTAssertEqual(XCTWaiter.wait(for: [again], timeout: 5), .completed)
    }

    /// A field whose row moves under the typing keeps focus: what is typed next still lands in it.
    @MainActor
    func testMovedRow() {
        let app = launched()
        app.buttons["add"].tap()
        let note = app.descendants(matching: .any)["note"].firstMatch
        let other = app.staticTexts["other"]
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: note)
        XCTAssertEqual(XCTWaiter.wait(for: [focused], timeout: 5), .completed)
        XCTAssertLessThan(note.frame.minY, other.frame.minY)
        app.typeText("up!")
        let moved = expectation(
            for: NSPredicate { _, _ in MainActor.assumeIsolated { note.frame.minY > other.frame.minY } },
            evaluatedWith: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 5), .completed, app.debugDescription)
        app.typeText("down")
        XCTAssertEqual(note.value as? String, "up!down")
    }

    /// A tap on a plan is heard as one tap, and a finger held still as one hold: lifting it adds no tap. A drag
    /// that starts on the plan scrolls the page and is heard as neither. A plan that hears only a hold hears no tap.
    @MainActor
    func testHold() {
        let app = launched()
        let plan = app.descendants(matching: .any)["plan"].firstMatch
        let touches = app.staticTexts["touches"]
        XCTAssertTrue(plan.waitForExistence(timeout: 5), app.debugDescription)
        let middle = plan.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        /// The plan has heard `words`, and a second later no more.
        func heard(_ words: String, line: UInt = #line) {
            let said = expectation(for: NSPredicate(format: "label == %@", words), evaluatedWith: touches)
            XCTAssertEqual(XCTWaiter.wait(for: [said], timeout: 5), .completed, touches.label, line: line)
            let more = expectation(for: NSPredicate(format: "label != %@", words), evaluatedWith: touches)
            more.isInverted = true
            XCTAssertEqual(XCTWaiter.wait(for: [more], timeout: 1.5), .completed, touches.label, line: line)
        }
        middle.tap()
        heard("Heard: tap")
        middle.press(forDuration: 1.5)
        heard("Heard: tap hold")
        let holds = app.descendants(matching: .any)["held-plan"].firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        holds.tap()
        heard("Heard: tap hold")
        holds.press(forDuration: 1.5)
        heard("Heard: tap hold hold")
        let top = plan.frame.minY
        middle.press(forDuration: 0, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -60)))
        XCTAssertLessThan(plan.frame.minY, top - 20)
        heard("Heard: tap hold hold")
    }

    /// The end of a long page comes into view.
    @MainActor
    func testScrollTo() {
        let app = launched()
        let end = app.staticTexts["end"]
        wait(end, hittable: false)
        app.buttons["to-end"].tap()
        wait(end, hittable: true)
    }

    /// Rows come as the list is scrolled, far and back, only some of them built; a list cut short
    /// under the finger shows its last rows.
    @MainActor
    func testLongList() {
        let app = launched()
        app.buttons["rows"].tap()
        XCTAssertTrue(app.staticTexts["Row 0"].waitForExistence(timeout: 5))
        for _ in 0..<6 { app.swipeUp(velocity: .fast) }
        wait(app.staticTexts["Row 0"], hittable: false)
        let far = shown(app)
        XCTAssertGreaterThan(far.min() ?? 0, 60, "\(far)")
        XCTAssertLessThan(far.count, 250, "\(far.count) rows built")
        // One after another, none missing.
        XCTAssertEqual(far, Array((far.first ?? 0)..<((far.first ?? 0) + far.count)))
        app.buttons["fewer"].tap()
        XCTAssertTrue(app.staticTexts["Row 29"].waitForExistence(timeout: 5), app.debugDescription)
        for _ in 0..<3 { app.swipeDown(velocity: .fast) }
        wait(app.staticTexts["Row 0"], hittable: true)
    }

    /// The numbers of the rows built, in order down the screen.
    @MainActor
    private func shown(_ app: XCUIApplication) -> [Int] {
        app.staticTexts.allElementsBoundByIndex.compactMap { Int($0.label.replacingOccurrences(of: "Row ", with: "")) }
    }
}
