import SwiftUI

/// The views the app brings itself, drawn where Roc places one (`Draw.native`): the app's host makes
/// one and hands it to its `RocScreen`. Without it a screen has no such view, and one that Roc draws
/// stops the app.
struct NativeViews {
    /// The view of this name, told these words, or `nil` for a name the app has none for. What the
    /// view says goes to the closure, and is dropped if Roc's `Draw.native` hears nothing.
    let view: @MainActor (_ name: String, _ words: String, _ say: @escaping @MainActor (String) -> Void) -> AnyView?
}

extension EnvironmentValues {
    /// The app's own views: none, unless its `RocScreen` was handed some.
    @Entry var nativeViews = NativeViews { _, _, _ in nil }
}

/// A view of the app's own, by its name.
struct RocNativeView: View {
    /// Its name and what it is told.
    let props: NativeProps
    /// Where what it says goes.
    let say: @MainActor (String) -> Void
    @Environment(\.nativeViews) private var views

    var body: some View {
        if let view = views.view(props.name, props.words, say) {
            view
        } else {
            RocViews.fatal("a native view \"\(props.name)\", which the app's Swift does not have")
        }
    }
}
