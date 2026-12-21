// The reminders example in a window, for its UI test (run.sh): the generic platform's host with the
// live services, and what Roc shows drawn as plain texts, with a button for each event the test
// sends.
import SwiftUI

/// The screen as the patches leave it; SwiftUI redraws on each turn.
@MainActor
@Observable
final class Screen {
    @ObservationIgnored private let shown = Shown()
    /// Every text, in order.
    private(set) var texts: [String] = []

    /// Applies one turn's patches.
    func apply(_ bytes: [UInt8]) {
        shown.apply(bytes)
        texts = shown.texts
    }
}

/// The reminders example in a window.
@main
struct RemindersWindowApp: App {
    @State private var screen: Screen
    @State private var app: TreeApp
    @Environment(\.scenePhase) private var phase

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

    /// The one window: what Roc shows, and the test's buttons.
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 24) {
                Text(screen.texts.first ?? "")
                Button("Allow") { app.event([1], "action") }
                Button("Next two minutes") { app.event([1], "text", Array(Self.times([1, 2]).utf8)) }
                Button("Tomorrow") { app.event([1], "text", Array(Self.times([24 * 60]).utf8)) }
            }
            .onChange(of: phase) { app.scene(phase) }
        }
    }

    /// The times `minutes` from now, as the example reads them typed.
    private static func times(_ minutes: [Int]) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd HH:mm"
        return minutes.map { format.string(from: Date(timeIntervalSinceNow: Double($0) * 60)) }.joined(separator: "\n")
    }
}
