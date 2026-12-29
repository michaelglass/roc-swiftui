/// Where the app's view is drawn: the one place, at the top. An app that draws `Draw.slot`s names its
/// own in place of this (ios/Slots.swift, for scripts/app.sh).
enum ReadySlot: String, Sendable, ViewSlots {
    /// The slot whose view is at the top.
    case top
}

/// The slots the host half draws in.
typealias AppSlot = ReadySlot
