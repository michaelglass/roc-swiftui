// The app's own service and view, by the names its Roc gives them.
import SwiftUI

// readme: natives
/// What the app brings: a boat, and a dial.
final class OwnNatives: Natives {
    init() {}

    func service(_ name: String) -> (any NativeService)? {
        name == "boat" ? Boat() : nil
    }

    func view(_ name: String, words: String, say: @escaping @MainActor (String) -> Void) -> AnyView? {
        name == "dial" ? AnyView(Gauge(value: min(Double(words) ?? 0, 60), in: 0...60) { Text("Places") }) : nil
    }
}

/// What the app brings of its own.
typealias AppNatives = OwnNatives

/// A boat that says where it is, twice a second, on its way to where it was last sent.
final class Boat: NativeService {
    private var (x, y) = (100.0, 150.0)
    private var goal = (x: 300.0, y: 180.0)

    /// Its places, `x,y`, until the listening is stopped.
    func listen(_ asking: String) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { said in
            let sailing = Task {
                while !Task.isCancelled {
                    x += (goal.x - x) / 10
                    y += (goal.y - y) / 10
                    said.yield("\(Int(x)),\(Int(y))")
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
            said.onTermination = { _ in sailing.cancel() }
        }
    }

    /// Sends it to `x,y`.
    func tell(_ words: String) {
        let place = words.split(separator: ",").compactMap { Double($0) }
        if place.count == 2 { goal = (place[0], place[1]) }
    }
}
// readme: end
