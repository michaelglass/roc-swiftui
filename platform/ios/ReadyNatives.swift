import SwiftUI

/// No services or views of the app's own. An app that has some names its own `AppNatives` in place of
/// this (a file Natives.swift in its ios/, mac/ or native/, for scripts/app.sh).
final class ReadyNatives: Natives {
    init() {}
    func service(_ name: String) -> (any NativeService)? { nil }
    func view(_ name: String, words: String, say: @escaping @MainActor (String) -> Void) -> AnyView? { nil }
}

/// What the app brings of its own.
typealias AppNatives = ReadyNatives
