// Runs the UI tests an app wrote in Roc (`UiTest`, packages/ui/roc) on a simulator, by real taps.
// Compile it into the app's UI test target, with the file `ui-tests.txt` the app's test spec wrote
// (`UiTest.sent`) among its resources. Each test starts the app anew; a step that fails ends its
// test, not the others.
import XCTest

final class RocUITests: XCTestCase {
    /// A step: its word, then what goes with it.
    private typealias Step = [String]

    /// A step that could not be taken.
    private struct Failed: Error {
        let why: String
    }

    /// Every test the app wrote.
    @MainActor
    func testRoc() throws {
        let file = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "ui-tests", withExtension: "txt"), "no ui-tests.txt")
        let sent = try String(contentsOf: file, encoding: .utf8)
        let tests = sent.split(separator: "\u{1d}").map { test in
            test.split(separator: "\u{1e}").map { $0.components(separatedBy: "\u{1f}") }
        }
        XCTAssertFalse(tests.isEmpty, "ui-tests.txt holds no test")
        for test in tests {
            guard let name = test.first?.first else { continue }
            XCTContext.runActivity(named: name) { _ in run(name, Array(test.dropFirst())) }
        }
    }

    @MainActor
    private func run(_ name: String, _ steps: [Step]) {
        let app = XCUIApplication()
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 30)
        for step in steps {
            let words = step.joined(separator: " ")
            do {
                try XCTContext.runActivity(named: words) { _ in try take(step, app) }
            } catch {
                let why = (error as? Failed)?.why ?? "\(error)"
                print("roc-ui-test FAIL \(name): \(words): \(why)")
                XCTFail("\(name): \(words): \(why)\n\(app.debugDescription)")
                return
            }
        }
        print("roc-ui-test ok \(name)")
    }

    @MainActor
    private func take(_ step: Step, _ app: XCUIApplication) throws {
        switch (step.first, step.count) {
        case ("tap", 2): try known(step[1], app).tap()
        case ("tap-at", 4): try place(step, app).tap()
        case ("hold-at", 4): try place(step, app).press(forDuration: 1)
        case ("type", 3):
            let field = try known(step[1], app)
            field.tap()
            field.typeText(step[2])
        case ("turn-on", 2): try turn(known(step[1], app), to: "1")
        case ("turn-off", 2): try turn(known(step[1], app), to: "0")
        case ("choose", 3):
            // Some pickers show their choices; the others have them in a menu, which a tap opens.
            let picker = try known(step[1], app)
            let choice = picker.buttons.matching(says(step[2])).firstMatch
            if choice.exists {
                choice.tap()
            } else {
                picker.tap()
                try there(app.buttons.matching(says(step[2])).firstMatch).tap()
            }
        case ("open-tab", 2): try there(app.tabBars.buttons[step[1]]).tap()
        case ("swipe-left", 2): try drag(known(step[1], app), x: -180, y: 0)
        case ("swipe-right", 2): try drag(known(step[1], app), x: 180, y: 0)
        case ("swipe-down", 2): try drag(known(step[1], app), x: 0, y: 180)
        case ("answer", 2): try there(app.alerts.buttons[step[1]]).tap()
        case ("see", 2): _ = try there(saying(step[1], app))
        case ("miss", 2):
            guard saying(step[1], app).waitForNonExistence(timeout: 5) else { throw Failed(why: "something says it") }
        default: throw Failed(why: "this host knows no such step")
        }
    }

    /// Where on a drawing a step says, in percents across and down it.
    @MainActor
    private func place(_ step: [String], _ app: XCUIApplication) throws -> XCUICoordinate {
        guard let across = Double(step[2]), let down = Double(step[3]) else { throw Failed(why: "it says no place") }
        return try known(step[1], app)
            .coordinate(withNormalizedOffset: CGVector(dx: across / 100, dy: down / 100))
    }

    /// The element known as `id`, once it is there.
    @MainActor
    private func known(_ id: String, _ app: XCUIApplication) throws -> XCUIElement {
        try there(app.descendants(matching: .any)[id].firstMatch)
    }

    /// The element once it is there. The wait is long because a busy Mac runs a simulator slowly; it ends
    /// as soon as the element shows.
    @MainActor
    private func there(_ element: XCUIElement) throws -> XCUIElement {
        guard element.waitForExistence(timeout: 40) else { throw Failed(why: "it is not on the screen") }
        return element
    }

    /// An element that says exactly `words`, as its label or as what a field holds.
    @MainActor
    private func saying(_ words: String, _ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ OR value == %@", words, words)).firstMatch
    }

    /// A choice's button: VoiceOver may read its title after what it chooses (`Glass: Large`).
    private func says(_ choice: String) -> NSPredicate {
        NSPredicate(format: "label == %@ OR label ENDSWITH %@", choice, ": " + choice)
    }

    @MainActor
    private func turn(_ toggle: XCUIElement, to state: String) throws {
        guard toggle.value as? String != state else { throw Failed(why: "it is there already") }
        // The switch itself, at the end of its row: a tap on the title turns nothing.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -25, dy: 0)).tap()
        let turned = expectation(for: NSPredicate(format: "value == %@", state), evaluatedWith: toggle)
        guard XCTWaiter.wait(for: [turned], timeout: 5) == .completed else { throw Failed(why: "it did not turn") }
    }

    /// Drags a card by its middle, and holds before letting go, so it is no flick.
    @MainActor
    private func drag(_ card: XCUIElement, x: CGFloat, y: CGFloat) {
        let middle = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(
            forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: x, dy: y)), withVelocity: .slow,
            thenHoldForDuration: 0.3)
    }
}
