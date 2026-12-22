// What Roc shows, drawn with plain SwiftUI, for the simulator tests whose app writes its tags by
// hand (picker-sim, reminders-sim): a stack, a text, a button, and a text area, which is drawn as
// a button for each text the test may type.
import SwiftUI

/// The screen as the patches leave it; SwiftUI redraws on each turn.
@MainActor
@Observable
final class Screen {
    @ObservationIgnored private let shown = Shown()
    /// The turns drawn so far: reading the root reads this, so a turn redraws.
    private var turns = 0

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

/// A text the test may type: its button's label, and the words, made at the tap.
struct Typing {
    let label: String
    let words: () -> String
}

/// A node of the app's tree, at `path`. What the person does goes to `send`: the node's path, the
/// event's name and its payload.
struct NodeView: View {
    let node: TreeSubtree
    let path: [UInt16]
    let typing: [Typing]
    let send: ([UInt16], String, [UInt8]) -> Void

    var body: some View {
        switch node {
        case .text(let words): Text(words)
        case .element("ui-button", _, _, _, let kids):
            Button {
                send(path, "action", [])
            } label: {
                NodeView.words(kids)
            }
        case .element("ui-text-area", _, _, _, _):
            ForEach(typing, id: \.label) { typed in
                Button(typed.label) { send(path, "text", Array(typed.words().utf8)) }
            }
        case .element(_, _, _, _, let kids):
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(kids.enumerated()), id: \.offset) { index, kid in
                    NodeView(node: kid, path: path + [UInt16(index)], typing: typing, send: send)
                }
            }
        }
    }

    /// A button's label: its texts.
    static func words(_ kids: [TreeSubtree]) -> Text {
        Text(kids.map { if case .text(let words) = $0 { words } else { "" } }.joined())
    }
}
