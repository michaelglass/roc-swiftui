// The contacts example with a window, for the document picker's UI test (run.sh): the generic
// platform's host (`TreeApp`) with the live services, each turn's patches kept by the example's
// `Shown`, drawn here with plain SwiftUI (the example writes its tags by hand: a stack, a text, a
// button), and a file opened into the app handed to `TreeApp.open`.
import SwiftUI

/// The screen as the patches leave it; SwiftUI redraws on each turn.
@MainActor
@Observable
final class Screen {
    @ObservationIgnored private let shown = Shown()
    /// The turns drawn so far: reading the root reads this, so a turn redraws.
    private(set) var turns = 0

    /// Applies one turn's patches.
    func apply(_ bytes: [UInt8]) {
        shown.apply(bytes)
        turns += 1
    }

    /// The tree on the screen.
    var root: TreeSubtree? {
        _ = turns
        return shown.root
    }
}

/// A node of the example's tree, at `path`: a stack of its kids, a text, or a button that sends
/// its tap to `tap` by the node's path.
struct NodeView: View {
    let node: TreeSubtree
    let path: [UInt16]
    let tap: ([UInt16]) -> Void

    var body: some View {
        switch node {
        case .text(let words): Text(words)
        case .element(let tag, _, _, _, let kids):
            if tag == "ui-button" {
                Button {
                    tap(path)
                } label: {
                    NodeView.words(kids)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(kids.enumerated()), id: \.offset) { index, kid in
                        NodeView(node: kid, path: path + [UInt16(index)], tap: tap)
                    }
                }
            }
        }
    }

    /// A button's label: its texts.
    static func words(_ kids: [TreeSubtree]) -> Text {
        Text(kids.map { if case .text(let words) = $0 { words } else { "" } }.joined())
    }
}

/// The contacts example in a window.
@main
struct ContactsWindowApp: App {
    /// What shows.
    @State private var screen: Screen
    /// The app, started: it owns Roc's model.
    @State private var app: TreeApp

    /// Starts the app, drawing its first tree into `screen`.
    init() {
        let screen = Screen()
        _screen = State(initialValue: screen)
        _app = State(
            initialValue: TreeApp(
                services: Services(
                    addressBook: LiveAddressBook(), settings: LiveSettings(),
                    fileImport: LiveFileImport.overForegroundScene(), storage: LiveStorage(),
                    dates: LiveDates(), notifications: LiveNotifications()),
                roc: RocThread(stackSize: 8 << 20),
                // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
                info: Bundle.main.infoDictionary ?? [:], draw: screen.apply))
    }

    /// The one window: the example's screen, and each file opened into the app handed to it.
    var body: some Scene {
        WindowGroup {
            ScrollView {
                if let root = screen.root {
                    NodeView(node: root, path: []) { app.event($0, "action") }.padding()
                }
            }
            .onOpenURL { app.open($0) }
        }
    }
}
