// The live notifications on a simulator made for the run (run.sh): iOS's prompt allowed, a set
// scheduled through Roc, and its two notifications seen as banners a minute apart: one with the app
// open, one from the Home Screen. Then a new set takes the place of one waiting.
import XCTest

final class RemindersUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func shows(_ element: XCUIElement, within seconds: TimeInterval, _ app: XCUIApplication, _ what: String) {
        XCTAssertTrue(element.waitForExistence(timeout: seconds), "no \(what):\n\(app.debugDescription)")
    }

    /// The simulator's notification service answers the app's first question. A new simulator's takes a
    /// minute or so (53 seconds for an app with no Roc in it, when this was written), and more than
    /// three on a very busy Mac.
    @MainActor
    func testAnswers() {
        let app = XCUIApplication()
        app.launch()
        shows(app.staticTexts["Not asked"], within: 900, app, "answer from a new simulator")
    }

    /// Asked, allowed, shown twice, and replaced.
    @MainActor
    func testReminders() {
        let app = XCUIApplication()
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launch()
        shows(app.staticTexts["Not asked"], within: 60, app, "answer before the prompt")
        app.buttons["Remind me"].tap()
        shows(home.alerts.buttons["Allow"], within: 20, home, "prompt")
        home.alerts.buttons["Allow"].tap()
        let waiting = app.staticTexts.matching(NSPredicate(format: "label CONTAINS ' waiting'")).firstMatch
        shows(waiting, within: 20, app, "set scheduled")

        app.buttons["Next two minutes"].tap()
        shows(app.staticTexts["2 waiting, 0 past, 0 beyond"], within: 10, app, "set of two")
        let banner = home.descendants(matching: .any).matching(identifier: "NotificationShortLookView").firstMatch
        shows(banner, within: 75, home, "banner over the open app")
        XCTAssertTrue(banner.label.contains("Post a card") && banner.label.contains("Due at"), banner.label)
        let first = banner.label
        XCTAssertTrue(banner.waitForNonExistence(timeout: 30), "the first banner stays up")
        XCUIDevice.shared.press(.home)
        shows(banner, within: 75, home, "banner on the Home Screen")
        XCTAssertNotEqual(banner.label, first)

        app.activate()
        shows(app.staticTexts["0 waiting, 2 past, 0 beyond"], within: 20, app, "set scheduled again on the return")
        XCTAssertTrue(banner.waitForNonExistence(timeout: 30), "the second banner stays up")
        app.buttons["Next two minutes"].tap()
        shows(app.staticTexts["2 waiting, 0 past, 0 beyond"], within: 10, app, "new set of two")
        app.buttons["Tomorrow"].tap()
        shows(app.staticTexts["1 waiting, 0 past, 0 beyond"], within: 10, app, "set in its place")
        XCTAssertTrue(banner.waitForNonExistence(timeout: 30), "a banner stays up")
        XCTAssertFalse(banner.waitForExistence(timeout: 65), "a notification of the set replaced showed")
    }
}
