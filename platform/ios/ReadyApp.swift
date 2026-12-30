// A whole app for a Roc one, on an iPhone or a Mac, ready to use (scripts/app.sh): the platform's host (`RocApp`) runs
// it, each turn's patches go into packages/ui's `RocViews`, and `RocScreen` draws it with SwiftUI.
// Each tap or keystroke goes back to Roc by its route; one whose element has gone is dropped.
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
/// The view Roc drew, as the patches leave it; SwiftUI redraws on each turn.
@MainActor
@Observable
final class Screen {
    @ObservationIgnored private var views = RocViews()
    /// The turns drawn so far: reading the root reads this, so a turn redraws.
    private(set) var turns = 0

    /// What Roc asks of the screen beside what it draws.
    let moves = ScreenMoves()

    /// Does one thing Roc asks of the screen.
    func move(_ to: ScreenMove) {
        switch to {
        case .focus(let name): moves.focus(name)
        case .scrollTo(let name): moves.scroll(to: name)
        case .hideKeyboard: moves.hideKeyboard()
        }
    }

    /// Applies one turn's patches to the view at the top.
    func apply(_ bytes: [UInt8]) {
        views.apply(ViewPatch.parse(bytes), in: .top)
        turns += 1
    }

    /// The view at the top, read (each element only if it changed).
    func root() -> RocChild {
        _ = turns
        return views.root()
    }

    /// Where `route` reaches now, as the path Roc dispatches on; none once its element went.
    func path(_ route: Route) -> [UInt16]? {
        views.reach(route).map { $0.map(UInt16.init) }
    }
}
// readme: end

/// The app: started once, drawn by `RocScreen`.
@main
struct ReadyApp: App {
    /// What shows.
    @State private var screen: Screen
    /// The app, started: it owns Roc's model.
    @State private var app: RocApp
    /// What the app brings of its own in Swift (`ios/`, `mac/` or `native/` beside its main.roc).
    @State private var natives: AppNatives
    /// Where the scene is: active, inactive or in the background.
    @Environment(\.scenePhase) private var phase

    /// Starts the app, drawing its first view into `screen`.
    init() {
        let screen = Screen()
        _screen = State(initialValue: screen)
        let natives = AppNatives()
        _natives = State(initialValue: natives)
        // readme: start
        _app = State(
            initialValue: RocApp(
                services: .live(native: natives.service),
                roc: RocThread(stackSize: 8 << 20),
                // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
                info: Bundle.main.infoDictionary ?? [:], draw: screen.apply, move: screen.move))
        // readme: end
    }

    /// The one window: Roc's screen.
    var body: some Scene {
        window {
            // readme: screen
            RocScreen(children: [screen.root()], moves: screen.moves, natives: NativeViews(view: natives.view)) {
                route, payload in
                guard let path = screen.path(route) else { return }
                app.event(path, route.event, payload)
            }
            // readme: end
            // A file opened into the app, which Roc hears if it takes any (`program.opening`).
            .onOpenURL { app.open($0) }
        }
        // readme: phase
        .onChange(of: phase) { app.scene(phase) }
        // readme: end
    }

    /// A window for the one screen: on a Mac there is no second one to open, and closing it ends the
    /// app.
    private func window(@ViewBuilder _ content: @escaping () -> some View) -> some Scene {
        #if os(iOS)
            WindowGroup { content() }
        #else
            Window(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "", id: "main") { content() }
        #endif
    }
}
