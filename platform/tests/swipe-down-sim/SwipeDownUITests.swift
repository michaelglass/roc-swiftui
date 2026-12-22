// The card that a swipe takes down too (packages/ui/host/RocSwipe.swift), driven by a finger on a
// simulator made for the run (run.sh): the app (main.roc) says which way each card went.
import XCTest

final class SwipeDownUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The app, launched, and its card.
    @MainActor
    private func launched() -> (XCUIApplication, XCUIElement) {
        let app = XCUIApplication()
        app.launch()
        let card = app.descendants(matching: .any)["card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30), app.debugDescription)
        return (app, card)
    }

    /// Drags from the card's middle by `x` and `y` points, slowly, and holds before letting go, so
    /// it is no flick; then waits until the app says the cards have gone `ways`, the card back in
    /// its place.
    @MainActor
    private func drag(_ app: XCUIApplication, x: CGFloat = 0, y: CGFloat, ways: String, line: UInt = #line) {
        let card = app.descendants(matching: .any)["card"].firstMatch
        let place = card.frame
        let middle = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(
            forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: x, dy: y)), withVelocity: .slow,
            thenHoldForDuration: 0.3)
        sleep(1)
        gone(ways, app, line: line)
        XCTAssertEqual(card.frame.minY, place.minY, accuracy: 1, line: line)
        XCTAssertEqual(card.frame.minX, place.minX, accuracy: 1, line: line)
    }

    /// Drags up or down by `y` as `drag`, and fails unless the words on the card moved with it.
    @MainActor
    private func scroll(_ app: XCUIApplication, y: CGFloat, ways: String, line: UInt = #line) {
        let card = app.descendants(matching: .any)["card"].firstMatch
        let before = card.screenshot().pngRepresentation
        drag(app, y: y, ways: ways, line: line)
        XCTAssertNotEqual(card.screenshot().pngRepresentation, before, "the words did not move", line: line)
    }

    /// Waits until the app says the cards have gone `ways`.
    @MainActor
    private func gone(_ ways: String, _ app: XCUIApplication, line: UInt) {
        let says = app.staticTexts["gone"]
        let said = expectation(for: NSPredicate(format: "label == %@", "Gone: " + ways), evaluatedWith: says)
        XCTAssertEqual(XCTWaiter.wait(for: [said], timeout: 5), .completed, "says \(says.label)", line: line)
    }

    /// Down is heard, far or fast, also with some drift to a side.
    @MainActor
    func testDown() {
        let (app, card) = launched()
        drag(app, y: 180, ways: "down")
        drag(app, x: 60, y: 180, ways: "down down")
        card.swipeDown(velocity: .fast)
        gone("down down down", app, line: #line)
    }

    /// A short drag down springs back, and so does one up.
    @MainActor
    func testSpringsBack() {
        let (app, _) = launched()
        drag(app, y: 60, ways: "")
        drag(app, y: -180, ways: "")
    }

    /// A sideways swipe that drifts down goes to its side.
    @MainActor
    func testSidewaysDrift() {
        let (app, _) = launched()
        drag(app, x: 160, y: 120, ways: "right")
        drag(app, x: -160, y: 120, ways: "right left")
    }

    /// Words taller than the card: down takes it from their top, and scrolls them back otherwise.
    @MainActor
    func testLongWords() {
        let (app, _) = launched()
        app.buttons["long"].tap()
        drag(app, y: 180, ways: "down")
        // Up the words go, and back down in two drags, the second ending past their top.
        scroll(app, y: -180, ways: "down")
        scroll(app, y: 100, ways: "down")
        scroll(app, y: 180, ways: "down")
        drag(app, y: 180, ways: "down down")
    }

    /// A card in a page that scrolls: a drag down brings the page back first, then takes the card.
    @MainActor
    func testInPage() {
        let (app, _) = launched()
        app.buttons["page"].tap()
        let card = app.descendants(matching: .any)["card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), app.debugDescription)
        let top = card.frame.minY
        let pull = { (y: CGFloat) in
            let from = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 200, dy: top + 200))
            from.press(
                forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: y)), withVelocity: .slow,
                thenHoldForDuration: 0.3)
            sleep(1)
        }
        pull(-120)
        XCTAssertLessThan(card.frame.minY, top - 60, "the page did not scroll")
        pull(200)
        gone("", app, line: #line)
        XCTAssertEqual(card.frame.minY, top, accuracy: 1)
        pull(200)
        gone("down", app, line: #line)
    }

    /// The next card's words fit, where the last one's were scrolled: down takes it.
    @MainActor
    func testShortAfterLong() {
        let (app, _) = launched()
        app.buttons["long"].tap()
        scroll(app, y: -180, ways: "")
        app.buttons["short"].tap()
        drag(app, y: 180, ways: "down")
    }
}
