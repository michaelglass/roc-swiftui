// A whole app for a Roc one, on an iPhone or a Mac, ready to use (scripts/app.sh): the platform's host (`RocApp`) runs
// it, each turn's patches go into packages/ui's `RocPane`, which draws it with SwiftUI.
// Each tap or keystroke goes back to Roc by its route; one whose element has gone is dropped.
import SwiftUI

extension RocPane {
    /// Does one thing Roc asks of the screen.
    func move(_ to: ScreenMove) {
        switch to {
        case .focus(let name): moves.focus(name)
        case .scrollTo(let name): moves.scroll(to: name)
        case .hideKeyboard: moves.hideKeyboard()
        }
    }
}

/// The app: started once, drawn by a `RocPane`.
@main
struct ReadyApp: App {
    /// What shows.
    @State private var screen: RocPane
    /// The app, started: it owns Roc's model.
    @State private var app: RocApp
    /// What the app brings of its own in Swift (`ios/`, `mac/` or `native/` beside its main.roc).
    @State private var natives: AppNatives
    /// Where the scene is: active, inactive or in the background.
    @Environment(\.scenePhase) private var phase

    /// Starts the app, drawing its first view into `screen`.
    init() {
        let screen = RocPane()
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
            RocPaneView(pane: screen, natives: NativeViews(view: natives.view)) { path, event, payload in
                app.event(path, event, payload)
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
