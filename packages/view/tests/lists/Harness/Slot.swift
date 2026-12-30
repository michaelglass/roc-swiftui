// What packages/ui's host half asks of an app, for a view drawn at the top alone.

/// The one place a view is drawn.
enum OneSlot: String, Hashable, Sendable {
    /// The whole screen.
    case top
}

typealias AppSlot = OneSlot

extension ClockWords {
    /// No list draws a clock.
    static func of(_: Int) -> String { fatalError("a clock in a list") }
}
