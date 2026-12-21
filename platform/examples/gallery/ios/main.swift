// The gallery on iOS: the generic platform's host (`TreeApp`) runs the app, each turn's patches go
// into packages/ui's `RocTree`, and `RocScreen` draws it with SwiftUI. Each tap or keystroke
// goes back to Roc by its route; one whose element has gone is dropped.
import SwiftUI

// readme: clock
/// How a clock reads: hours, minutes and seconds, as `1:02:03`.
extension ClockWords {
    /// `seconds` as hours, minutes and seconds.
    static func of(_ seconds: Int) -> String {
        let (hours, rest) = seconds.quotientAndRemainder(dividingBy: 3600)
        let (minutes, secs) = rest.quotientAndRemainder(dividingBy: 60)
        return "\(hours):" + String(format: "%02d:%02d", minutes, secs)
    }
}
// readme: end

// readme: screen-class
/// The tree Roc drew, as the patches leave it; SwiftUI redraws on each turn.
@MainActor
@Observable
final class Screen {
    @ObservationIgnored private var tree = RocTree()
    /// The turns drawn so far: reading the root reads this, so a turn redraws.
    private(set) var turns = 0

    /// Applies one turn's patches to the tree at the top.
    func apply(_ bytes: [UInt8]) {
        tree.apply(TreePatch.parse(bytes), in: .top)
        turns += 1
    }

    /// The tree at the top, read (each element only if it changed).
    func root() -> RocChild {
        _ = turns
        return tree.root()
    }

    /// Where `route` reaches now, as the path Roc dispatches on; none once its element went.
    func path(_ route: Route) -> [UInt16]? {
        tree.reach(route).map { $0.map(UInt16.init) }
    }
}
// readme: end

/// The gallery app: started once, drawn by `RocScreen`.
@main
struct GalleryApp: App {
    /// What shows.
    @State private var screen: Screen
    /// The app, started: it owns Roc's model.
    @State private var app: TreeApp
    /// Where the scene is: active, inactive or in the background.
    @Environment(\.scenePhase) private var phase

    /// Starts the app, drawing its first tree into `screen`.
    init() {
        let screen = Screen()
        _screen = State(initialValue: screen)
        // readme: start
        _app = State(
            initialValue: TreeApp(
                services: Services(
                    addressBook: LiveAddressBook(), settings: LiveSettings(),
                    fileImport: LiveFileImport.overForegroundScene(), storage: LiveStorage(),
                    dates: LiveDates(), notifications: LiveNotifications()),
                roc: RocThread(stackSize: 8 << 20),
                // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
                info: Bundle.main.infoDictionary ?? [:], draw: screen.apply))
        // readme: end
    }

    /// The one window: Roc's screen.
    var body: some Scene {
        WindowGroup {
            // readme: screen
            RocScreen(children: [screen.root()]) { route, payload in
                guard let path = screen.path(route) else { return }
                app.event(path, route.event, payload)
            }
            // readme: end
        }
        // readme: phase
        .onChange(of: phase) { app.scene(phase) }
        // readme: end
    }
}
