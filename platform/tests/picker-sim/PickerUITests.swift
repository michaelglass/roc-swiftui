// The live document picker, driven on a simulator made for the run (run.sh): a file put in this
// app's folder in Files (On My iPhone) is picked and read, and a picker is cancelled. The picker
// runs in a process of iOS's own, but its elements reach the app's accessibility tree. And a vCard
// opened into the app by run.sh (`simctl openurl`, launching it) shows as read.
import XCTest

final class PickerUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The app, launched, with its import button on screen.
    @MainActor
    private func launched() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Import a file"].waitForExistence(timeout: 30), app.debugDescription)
        return app
    }

    /// Waits for `element`, failing with the screen's view if it does not come.
    @MainActor
    private func found(_ element: XCUIElement, in app: XCUIApplication, _ what: String) -> XCUIElement {
        XCTAssertTrue(element.waitForExistence(timeout: 20), "no \(what):\n\(app.debugDescription)")
        return element
    }

    /// The picker shows, the person browses to this app's folder On My iPhone and picks the
    /// file; the app shows its name and byte count.
    @MainActor
    func testPickAFile() {
        guard let name = ProcessInfo.processInfo.environment["PICKED"] else { return XCTFail("run.sh names the file") }
        let app = launched()
        app.buttons["Import a file"].tap()
        found(app.buttons["Browse"], in: app, "Browse tab").tap()
        found(app.staticTexts["On My iPhone"].firstMatch, in: app, "On My iPhone").tap()
        // A tap on a folder's icon, or on the More menu, opens nothing on a simulator (tried: a
        // tap, a double tap, a tap on its name, on its icon): the picker's search finds the file
        // instead, once the simulator has indexed it, which run.sh waits for.
        let search = found(app.searchFields["Search"].firstMatch, in: app, "the picker's search")
        search.tap()
        // A new simulator's keyboard first shows a tip over itself ("Speed up your typing…"),
        // which takes no typing until it is closed.
        let tip = app.buttons["Continue"].firstMatch
        if tip.waitForExistence(timeout: 5) { tip.tap() }
        search.typeText(name)
        let notes = app.cells.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        found(notes, in: app, name).tap()
        found(app.staticTexts["\(name).txt: 23 bytes"], in: app, "the file read")
    }

    /// The picker shows and the person cancels it: the app says no file was picked.
    @MainActor
    func testCancel() {
        let app = launched()
        app.buttons["Import a file"].tap()
        found(app.buttons["Browse"], in: app, "Browse tab").tap()
        found(app.buttons["Cancel"].firstMatch, in: app, "Cancel").tap()
        found(app.staticTexts["No file picked"], in: app, "the cancel heard")
    }

    /// A vCard run.sh opened into the app (launching it, by `simctl openurl`): read and shown.
    /// Only `activate`d, not launched, so the app keeps what it was opened with.
    @MainActor
    func testOpenedFile() {
        let app = XCUIApplication()
        app.activate()
        found(app.staticTexts["Opened opened.vcf: 100 bytes"], in: app, "the vCard opened")
    }
}
