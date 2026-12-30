import SwiftUI

/// What an app brings of its own in Swift, for the ready-made app (platform/ios/ReadyApp.swift): its
/// services and its views, by the names its Roc gives them. One is made at launch and kept, so a view
/// and a service may share what they hold (a camera). The app names its own `AppNatives`, in place of
/// `ReadyNatives`, which has none.
@MainActor
protocol Natives: AnyObject {
    /// Made once, at launch, before Roc starts.
    init()
    /// The service Roc calls `name` (`Subscription.listen`, `Effect.tell`); `nil` for a name there is none for, which
    /// stops the app.
    func service(_ name: String) -> (any NativeService)?
    /// The view Roc draws as `Draw.native`, told `words`; `nil` for a name there is none for, which
    /// stops the app. What the view says goes to `say`.
    func view(_ name: String, words: String, say: @escaping @MainActor (String) -> Void) -> AnyView?
}

/// A service the app brings itself, for what the platform has none for: by the
/// name the app's Swift gives it (`Services`' `native`). One is made for each name, when it is first
/// needed, and kept as long as the app. What passes between it and Roc is text, in a form the app
/// picks.
@MainActor
protocol NativeService: AnyObject {
    /// The Info.plist keys whose words the system shows when this service asks the person: the host
    /// checks that the app has them when Roc first uses the service.
    var usageKeys: [String] { get }

    /// What the service says to one listening (`Subscription.listen`), which asks for `asking`: words, until it
    /// has no more or throws (Roc hears why, as the error describes itself). When the app no
    /// longer asks for it the stream is terminated: stop the work behind it there (`onTermination`).
    func listen(_ asking: String) -> AsyncThrowingStream<String, any Error>

    /// Something the app tells the service (`Effect.tell`).
    func tell(_ words: String)
}

extension NativeService {
    /// None: the service asks the person nothing.
    var usageKeys: [String] { [] }

    /// Nothing: a service the app only listens to.
    func tell(_ words: String) {}
}
