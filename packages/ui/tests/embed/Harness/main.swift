// The SwiftUI half with no platform of ours: the state is Swift's own, as a host that keeps it in signals, a store
// or anything else would have it. One window has two cards that Roc draws, each pressed as a person presses it.
import AppKit
import SwiftUI

// readme: embed-swift
/// A card Roc draws, whose name and count are kept here.
@MainActor
final class Card: Identifiable {
    let pane = RocPane()
    private(set) var name: String
    private(set) var count: UInt64
    /// What Roc drew last, which only Roc can free.
    private var held: RocBox?

    init(name: String, count: UInt64) {
        self.name = name
        self.count = count
        show(Roc.cardStart(name, count))
    }

    /// The person did something: Roc says what they asked for, and what comes of it is decided here.
    func heard(_ path: [UInt16], _ event: String, _ payload: [UInt8]) {
        let heard = Roc.cardHeard(held, path, event, payload)
        held = heard.held.pointer
        switch heard.asked {
        case .nothing: return
        case .for(.add): count += 1
        case .for(.rename(let words)): name = words
        }
        show(Roc.cardTurn(held, name, count))
    }

    private func show(_ turn: Turn) {
        held = turn.held.pointer
        pane.apply(turn.patches)
    }

    isolated deinit { Roc.cardDrop(held) }
}

/// A window of SwiftUI's own, with Roc's cards in it.
struct Cards: View {
    let cards: [Card]

    var body: some View {
        HStack(alignment: .top) {
            ForEach(cards) { card in RocPaneView(pane: card.pane, heard: card.heard) }
        }
    }
}
// readme: end

/// What an element in a window says of itself. SwiftUI's own are no `NSAccessibilityProtocol` to Swift, but answer
/// its methods by name.
@MainActor
func said(_ element: NSObject, _ what: String) -> String? {
    element.responds(to: NSSelectorFromString(what)) ? element.value(forKey: what) as? String : nil
}

/// Everything in `element` that VoiceOver finds, in order.
@MainActor
func found(_ element: NSObject) -> [NSObject] {
    let kids =
        element.responds(to: NSSelectorFromString("accessibilityChildren"))
        ? element.value(forKey: "accessibilityChildren") as? [NSObject] ?? [] : []
    return [element] + kids.flatMap(found)
}

/// Lets SwiftUI draw.
@MainActor
func drawn() { RunLoop.main.run(until: .now + 0.3) }

@MainActor
func inAWindow() {
    let (tea, milk) = (Card(name: "Tea", count: 1), Card(name: "Milk", count: 4))
    let view = NSHostingView(rootView: Cards(cards: [tea, milk]))
    // On no screen, so in no one's way; SwiftUI draws only in a window that is up.
    let window = NSWindow(
        contentRect: NSRect(x: -20_000, y: -20_000, width: 600, height: 400), styleMask: [.borderless],
        backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = view
    window.orderBack(nil)
    func texts() -> [String] {
        found(view).compactMap { said($0, "accessibilityValue") ?? said($0, "accessibilityLabel") }
    }
    /// Presses the button of the card at `index`.
    func press(_ index: Int) {
        let buttons = found(view).filter { said($0, "accessibilityIdentifier") == "add" }
        guard buttons.count == 2 else { return check("each card has its button", false, "\(buttons.count)") }
        buttons[index].perform(NSSelectorFromString("accessibilityPerformPress"))
        drawn()
    }
    drawn()
    check("both cards are in the window", texts().contains("Tea: 1") && texts().contains("Milk: 4"), "\(texts())")
    press(1)
    check("a press on one changes that one", texts().contains("Tea: 1") && texts().contains("Milk: 5"), "\(texts())")
    check("and its lazy part", texts().filter { $0 == "A line" }.count == 6, "\(texts())")
    press(0)
    check(
        "a press on the other changes the other", texts().contains("Tea: 2") && texts().contains("Milk: 5"),
        "\(texts())")
    check("the counts are Swift's", tea.count == 2 && milk.count == 5)
    window.close()
}

/// A card typed in and pressed with no window, then gone.
@MainActor
func leaksNothing() {
    let before = contacts_live_blocks()
    do {
        let card = Card(name: "Tea", count: 1)
        card.heard([2], "text", Array("Green tea".utf8))
        card.heard([3], "action", [])
        card.heard([9], "action", [])
        check("what is typed and pressed is asked of the host", card.name == "Green tea" && card.count == 2)
    }
    check("nothing leaks", contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")
}

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
// SwiftUI says what is in a window only once something like VoiceOver asks.
// By name: the method is deprecated, and is still the one macOS calls.
application.perform(
    NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface")
leaksNothing()
inAWindow()
exit(failures == 0 ? 0 : 1)
