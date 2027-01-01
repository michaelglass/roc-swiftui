// The controls an app uses, and no others, in a window on this Mac.
import AppKit
import SwiftUI

@MainActor
func found(_ element: NSObject) -> [NSObject] {
    let name = "accessibilityChildren"
    let kids =
        element.responds(to: NSSelectorFromString(name)) ? element.value(forKey: name) as? [NSObject] ?? [] : []
    return [element] + kids.flatMap(found)
}

@MainActor
func said(_ element: NSObject, _ what: String) -> Any? {
    element.responds(to: NSSelectorFromString(what)) ? element.value(forKey: what) : nil
}

@MainActor
func inAWindow() {
    let pane = RocPane()
    var (name, count) = ("nothing", UInt64(4))
    let start = Roc.cardStart(name, count)
    var held = start.held.pointer
    pane.apply(start.patches)
    defer { Roc.cardDrop(held) }
    let view = NSHostingView(
        rootView: RocPaneView(pane: pane) { path, event, payload in
            let heard = Roc.cardHeard(held, path, event, payload)
            held = heard.held.pointer
            guard case .for(.rename(let words)) = heard.asked else { return }
            name = words
            let turn = Roc.cardTurn(held, name, count)
            held = turn.held.pointer
            pane.apply(turn.patches)
        })
    let window = NSWindow(
        contentRect: NSRect(x: -20_000, y: -20_000, width: 400, height: 300), styleMask: [.borderless],
        backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = view
    window.orderBack(nil)
    func drawn() { RunLoop.main.run(until: .now + 0.4) }
    func texts() -> [String] {
        found(view).compactMap { (said($0, "accessibilityValue") ?? said($0, "accessibilityLabel")) as? String }
    }
    drawn()
    let sliders = found(view).filter { said($0, "accessibilityRole") as? String == "AXSlider" }
    check(
        "the slider shows Roc's number", (said(sliders.first ?? NSObject(), "accessibilityValue") as? NSNumber) == 4,
        "\(sliders) \(texts())")
    _ = sliders.first?.perform(NSSelectorFromString("accessibilityPerformIncrement"))
    drawn()
    check(
        "moved, it sends Roc the new one", texts().contains { $0.hasPrefix("Heard ") && $0 != "Heard nothing" },
        "\(texts())")
    func turn(_ to: String) {
        name = to
        let turn = Roc.cardTurn(held, name, count)
        held = turn.held.pointer
        pane.apply(ViewPatch.parse(turn.patches))  // as a host that reads them itself
        drawn()
    }
    turn("sheet")
    let up = window.sheets.count
    turn("nothing")
    check(
        "a sheet in a group of two comes up once, and goes with Roc's", up == 1 && window.sheets.isEmpty,
        "\(up), then \(window.sheets.count)")
    turn("folded sheet")
    check("a sheet in a closed group stays away", window.sheets.isEmpty, "\(window.sheets.count)")
    turn("nothing")
    for name in ["section sheet", "bare sheet"] {
        turn(name)
        let up = window.sheets.count
        turn("nothing")
        check("a \(name) comes up once, and goes", up == 1 && window.sheets.isEmpty, "\(up), \(window.sheets.count)")
    }
    turn("closed sheet")
    check("a sheet in a closed popover waits for it", window.sheets.isEmpty, "\(window.sheets.count)")
    turn("popover sheet")
    drawn()
    let over = NSApplication.shared.windows.flatMap(\.sheets).count
    check("and comes up over it once it is open", over == 1 && window.sheets.isEmpty, "\(over), \(window.sheets.count)")
    turn("nothing")
    drawn()
    turn("empty")
    check("a slider through no range at all stops nothing", texts().contains("Heard empty"), "\(texts())")
    check("the section is there, closed", !texts().contains("Inside"), "\(texts())")
    window.close()
}

check(
    "only the controls used are in the app",
    UsedControls.all.map { $0.tag } == [
        "roc-swiftui-control(disclosure-group)", "roc-swiftui-modifier(grid-cell-columns)",
        "roc-swiftui-control(group)", "roc-swiftui-modifier(layout-priority)", "roc-swiftui-modifier(popover)",
        "roc-swiftui-control(section)", "roc-swiftui-control(slider)",
    ],
    "\(UsedControls.all)")
// Roc's day is the same day on a phone that counts years as Thailand or Japan does.
for name in [Calendar.Identifier.gregorian, .buddhist, .japanese, .hebrew] {
    let calendar = Calendar(identifier: name)
    let parts = RocDay(word: "2026-1-2")?.components(in: calendar)
    let back = parts.flatMap { RocDay($0, in: calendar) }
    check("a day in the \(name) calendar", back == RocDay(word: "2026-1-2"), "\(String(describing: parts))")
}
check(
    "the Buddhist year is theirs",
    RocDay(word: "2026-1-2")?.components(in: Calendar(identifier: .buddhist))?.year == 2569)
check(
    "a colour made see-through keeps itself",
    RocColor(picked: Color(red: 1, green: 0.5, blue: 0).opacity(0)).word == "ff8000:1")
check("clear is clear", RocColor(picked: .clear).word == "clear")
check("30 February is no day", RocDay(word: "2026-2-30")?.components(in: .current) == nil)
let chinese = Calendar(identifier: .chinese)
check(
    "a day of a leap month comes back",
    RocDay(word: "2009-6-23")?.components(in: chinese).flatMap { RocDay($0, in: chinese) } == RocDay(word: "2009-6-23"))
check("a slider of too many steps has none", 1.0.step(in: 0...1e15) == nil && 1.0.step(in: 0...10) == 1)
func range(_ words: String) -> ClosedRange<Double> {
    var read = Attributes(RocViews.Element(name: "a test's", attributes: ["range": words], children: [], events: [:]))
    return read.range("range")
}
check("a range without an end has no end", range("0 inf").upperBound > 1e300 && range("-inf -5").upperBound == -5)
check("one that is none is empty", range("3 1") == 3...3 && range("nan nan") == 0...0)
let application = NSApplication.shared
application.setActivationPolicy(.accessory)
application.perform(
    NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface")
inAWindow()
exit(failures == 0 ? 0 : 1)
