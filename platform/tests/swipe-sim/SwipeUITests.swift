// The swiped card (packages/ui/host/RocSwipe.swift), driven by a finger on a simulator made for the
// run (run.sh), in the gallery's Log: what Roc hears shows as the litres on the card.
import XCTest

final class SwipeUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The gallery, launched on its Log, and its card.
    @MainActor
    private func launched(_ arguments: [String] = []) -> (XCUIApplication, XCUIElement) {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        let log = app.tabBars.buttons["Log"]
        XCTAssertTrue(log.waitForExistence(timeout: 30), app.debugDescription)
        log.tap()
        let card = app.descendants(matching: .any)["glass"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 20), app.debugDescription)
        says("0.5 of 2.0 litres", card, app)
        return (app, card)
    }

    /// Waits until the card says `words`, back in its place.
    @MainActor
    private func says(_ words: String, _ card: XCUIElement, _ app: XCUIApplication, line: UInt = #line) {
        let said = expectation(for: NSPredicate(format: "label == %@", words), evaluatedWith: card)
        XCTAssertEqual(
            XCTWaiter.wait(for: [said], timeout: 5), .completed, "says \(card.label):\n\(app.debugDescription)",
            line: line)
    }

    /// Drags the card by `x` and `y` points from its middle, slowly, and holds before letting go, so
    /// it is no flick.
    @MainActor
    private func drag(_ card: XCUIElement, x: CGFloat, y: CGFloat = 0) {
        let middle = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(
            forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: x, dy: y)), withVelocity: .slow,
            thenHoldForDuration: 0.3)
    }

    /// Each swipe is heard once, and the card is back in its place for the next.
    @MainActor
    func testSwipes() {
        let (app, card) = launched()
        let place = card.frame
        drag(card, x: 150)
        says("0.75 of 2.0 litres", card, app)
        XCTAssertEqual(card.frame.minX, place.minX, accuracy: 1)
        card.swipeRight(velocity: .fast)
        says("1.0 of 2.0 litres", card, app)
        drag(card, x: -150)
        says("Nothing yet of 2.0 litres", card, app)
        XCTAssertEqual(card.frame.minX, place.minX, accuracy: 1)
    }

    /// A short drag springs back and is not heard.
    @MainActor
    func testShortDrag() {
        let (app, card) = launched()
        let place = card.frame
        drag(card, x: 60)
        sleep(1)
        says("0.5 of 2.0 litres", card, app)
        XCTAssertEqual(card.frame.minX, place.minX, accuracy: 1)
    }

    /// How far the page scrolls for a drag of 80 points up from the middle of `id`, on a new launch.
    /// At the largest text size, so the page is taller than the screen.
    @MainActor
    private func scrolled(from id: String) -> CGFloat {
        let (app, card) = launched(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let place = card.frame
        drag(app.descendants(matching: .any)[id].firstMatch, x: 0, y: -80)
        sleep(1)
        XCTAssertEqual(card.frame.minX, place.minX, accuracy: 1)
        says("0.5 of 2.0 litres", card, app)
        return place.minY - card.frame.minY
    }

    /// The page scrolls under a drag up on the chart: what `testScrolls` measures against.
    @MainActor
    func testScrollsByTheChart() {
        XCTAssertGreaterThan(scrolled(from: "chart"), 40)
    }

    /// A drag up that starts on the card scrolls the page too, and is not heard.
    @MainActor
    func testScrolls() {
        XCTAssertGreaterThan(scrolled(from: "glass"), 40, "the card holds the page still")
    }
}
