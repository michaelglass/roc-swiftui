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
    check("the section is there, closed", !texts().contains("Inside"), "\(texts())")
    window.close()
}

check(
    "only the controls used are in the app",
    UsedControls.all.map { $0.tag } == ["roc-swiftui-control(disclosure-group)", "roc-swiftui-control(slider)"],
    "\(UsedControls.all)")
let application = NSApplication.shared
application.setActivationPolicy(.accessory)
application.perform(
    NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface")
inAWindow()
exit(failures == 0 ? 0 : 1)
