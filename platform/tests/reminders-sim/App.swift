// The app of typed times (main.roc) in a window, for its UI test (run.sh): the generic platform's
// host with the live services.
import SwiftUI

/// The app in a window.
@main
struct RemindersWindowApp: App {
    @State private var screen: Screen
    @State private var app: RocApp
    @Environment(\.scenePhase) private var phase

    /// Starts the app, drawing its first view into `screen`.
    init() {
        let screen = Screen()
        _screen = State(initialValue: screen)
        _app = State(
            initialValue: RocApp(
                services: .live(), roc: RocThread(stackSize: 8 << 20),
                // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
                info: Bundle.main.infoDictionary ?? [:], draw: screen.apply, move: { _ in }))
    }

    /// The one window: what Roc shows, with the times the test types.
    var body: some Scene {
        WindowGroup {
            VStack {
                if let root = screen.root {
                    NodeView(node: root, path: [], typing: Self.typing) { app.event($0, $1, $2) }
                }
            }
            .onChange(of: phase) { app.scene(phase) }
        }
    }

    private static let typing = [
        Typing(label: "Next two minutes") { times([1, 2]) },
        Typing(label: "Tomorrow") { times([24 * 60]) },
    ]

    /// The times `minutes` from now, as the app reads them typed.
    private static func times(_ minutes: [Int]) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd HH:mm"
        return minutes.map { format.string(from: Date(timeIntervalSinceNow: Double($0) * 60)) }.joined(separator: "\n")
    }
}
