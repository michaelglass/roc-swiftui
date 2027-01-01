// Draws every control and modifier, one after another, each long enough to be on the screen. Prints the number of
// each before it is drawn, so the last one printed is the one that stopped the app.
import SwiftUI

@MainActor
@Observable
final class Draws {
    let pane = RocPane()
    /// Which is on the screen.
    @ObservationIgnored private var at: UInt64
    @ObservationIgnored private let end: UInt64
    @ObservationIgnored private var held: UnsafeMutableRawPointer
    /// How many times a control told Roc something.
    @ObservationIgnored private(set) var heard = 0

    init(from: UInt64, to: UInt64) {
        (at, end) = (from, to)
        print("draws \(from)")
        let start = Roc.cardStart("Drawn", from)
        held = start.held.pointer
        pane.apply(start.patches)
    }

    /// The next, until the last has been drawn.
    func all() async {
        while at < end {
            try? await Task.sleep(for: .milliseconds(120))
            at += 1
            if at < end { print("draws \(at)") }
            let turn = Roc.cardTurn(held, "Drawn", at)
            held = turn.held.pointer
            pane.apply(turn.patches)
        }
        try? await Task.sleep(for: .milliseconds(500))
        print("drew all")
        exit(0)
    }

    func hear(_ path: [UInt16], _ event: String, _ payload: [UInt8]) {
        held = Roc.cardHeard(held, path, event, payload).held.pointer
        heard += 1
    }
}

@main
struct EveryApp: App {
    @State private var draws = {
        setvbuf(stdout, nil, _IONBF, 0)
        let from = ProcessInfo.processInfo.environment["FROM"].flatMap { UInt64($0) } ?? 0
        let to = ProcessInfo.processInfo.environment["TO"].flatMap { UInt64($0) } ?? 0
        return Draws(from: from, to: to)
    }()

    var body: some Scene {
        WindowGroup {
            RocPaneView(pane: draws.pane) { draws.hear($0, $1, $2) }
                .task { await draws.all() }
        }
    }
}
