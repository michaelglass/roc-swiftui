import SwiftUI

/// Moves of the screen that Roc asks for beside what it draws: focus in a field, a scroll to a part,
/// the keyboard away. The app's host makes one, hands it to its `RocScreen`, and calls it as Roc
/// asks. A part is known by the name its view gives it (`Draw.named`). One that is not there, nor
/// comes within a second (a page sliding in), is let be, so nothing moves long after it was asked.
@MainActor
@Observable
final class ScreenMoves {
    /// A part asked for: its name, and which ask it was, so the same part can be asked for again.
    struct Asked: Equatable {
        /// The part's name.
        let name: String
        fileprivate let number: Int
    }

    /// The field to take focus.
    private(set) var focus: Asked?
    /// The part to scroll to.
    private(set) var scroll: Asked?
    @ObservationIgnored private var number = 0

    /// Focus in the field named `name`, which raises its keyboard.
    func focus(_ name: String) { ask(\.focus, name) }

    /// The scrolls that hold the part named `name` move it to their top, or as near as they reach.
    func scroll(to name: String) { ask(\.scroll, name) }

    /// Focus out of whatever field has it, and so the keyboard away.
    func hideKeyboard() {
        focus = nil
        #if os(iOS)
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #else
            NSApp.keyWindow?.makeFirstResponder(nil)
        #endif
    }

    private func ask(_ part: ReferenceWritableKeyPath<ScreenMoves, Asked?>, _ name: String) {
        number += 1
        let asked = Asked(name: name, number: number)
        self[keyPath: part] = asked
        Task {
            try? await Task.sleep(for: .seconds(1))
            if self[keyPath: part] == asked { self[keyPath: part] = nil }
        }
    }
}

/// A named part's identity in its scroll.
struct PartName: Hashable {
    /// The name.
    let name: String
}

extension EnvironmentValues {
    /// The name of the part a view is in (`Draw.named`), the innermost if several.
    @Entry var part: PartName?
}

/// A field that takes focus when Roc asks for the part it is in.
private struct FocusedByName: ViewModifier {
    /// Whether the field has focus.
    let focused: FocusState<Bool>.Binding
    @Environment(\.part) private var part
    @Environment(ScreenMoves.self) private var moves: ScreenMoves?

    func body(content: Content) -> some View {
        content
            .focused(focused)
            .onChange(of: moves?.focus, initial: true) { _, asked in
                if let asked, asked.name == part?.name { focused.wrappedValue = true }
            }
    }
}

/// A scroll that moves to the part Roc asks for.
private struct ScrolledByName: ViewModifier {
    let proxy: ScrollViewProxy
    @Environment(ScreenMoves.self) private var moves: ScreenMoves?

    func body(content: Content) -> some View {
        content.onChange(of: moves?.scroll, initial: true) { _, asked in
            guard let asked else { return }
            // Once this turn's view is laid out: the part may have come with it.
            Task { withAnimation { proxy.scrollTo(PartName(name: asked.name), anchor: .top) } }
        }
    }
}

extension View {
    /// Focus as `focused` says, and when Roc asks for the part this field is in.
    func focusedByName(_ focused: FocusState<Bool>.Binding) -> some View {
        modifier(FocusedByName(focused: focused))
    }

    /// Scrolls, through `proxy`, to the part Roc asks for.
    func scrolledByName(_ proxy: ScrollViewProxy) -> some View {
        modifier(ScrolledByName(proxy: proxy))
    }
}
