// The contacts example with a window, for the document picker's UI test (run.sh): the generic
// platform's host with the live services, and a file opened into the app handed to `TreeApp.open`.
import SwiftUI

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
                services: .live(),
                roc: RocThread(stackSize: 8 << 20),
                // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
                info: Bundle.main.infoDictionary ?? [:], draw: screen.apply))
    }

    /// The one window: the example's screen, and each file opened into the app handed to it.
    var body: some Scene {
        WindowGroup {
            ScrollView {
                if let root = screen.root {
                    NodeView(node: root, path: [], typing: []) { app.event($0, $1, $2) }.padding()
                }
            }
            .onOpenURL { app.open($0) }
        }
    }
}
