import SwiftUI

/// One view that Roc draws: the whole window, or a part of a SwiftUI app. It knows nothing of who keeps the state:
/// the host hands it the patches Roc makes (`View.mount`, then `View.Drawn.turn`), and hears what the person does
/// from its `RocPaneView`. A window may hold several, each with a view and node ids of its own.
@MainActor
@Observable
final class RocPane {
    @ObservationIgnored private var views = RocViews()
    /// The patches applied so far: reading the view reads this, so each redraws it.
    private var turns = 0

    /// What Roc asks of the screen beside what it draws.
    let moves = ScreenMoves()

    /// Changes the view: the first patches mount it.
    func apply(_ patches: [UInt8]) { apply(ViewPatch.parse(patches)) }

    /// As above, for a host whose Roc says its changes in another form, which the host has read.
    func apply(_ patches: [ViewPatch]) {
        views.apply(patches, in: .top)
        turns += 1
    }

    /// What it shows, each element read only if it changed: nothing until the first patches.
    var children: [RocChild] {
        _ = turns
        return views.viewRoots[.top] == nil ? [] : [views.root()]
    }

    /// Where `route` reaches now, as the path Roc dispatches on; none once its element went.
    func path(_ route: Route) -> [UInt16]? {
        views.reach(route).map { $0.map(UInt16.init) }
    }
}

/// A `RocPane` on the screen.
struct RocPaneView: View {
    let pane: RocPane
    /// The app's own views, if it has any (`Draw.native`).
    var natives: NativeViews?
    /// A tap or keystroke, as `View.dispatch` takes it: the node's path, the event's name and its payload.
    let heard: @MainActor (_ path: [UInt16], _ event: String, _ payload: [UInt8]) -> Void

    var body: some View {
        RocScreen(children: pane.children, moves: pane.moves, natives: natives) { route, payload in
            guard let path = pane.path(route) else { return }
            heard(path, route.event, payload)
        }
    }
}
