// A pick's answer, given once, with a watchdog on one step only: the picker appearing. UIKit only
// logs a presentation it refuses, and a document picker presents only once its remote view has
// loaded (seconds, on a simulator), so neither `present` returning nor a check soon after can tell
// a refusal from a picker still coming. The picker's own `viewDidAppear` says it came; if it has
// not, and nothing presents it, when the patience runs out, the answer is that it did not appear.
// Once it appears, the person may browse for as long as they like. Foundation only, so the Mac
// harness drives it with a fake presenter.
import Foundation

/// One pick's answer: what the picker reports, its being closed, or its not appearing.
@MainActor
final class PickerWatch {
    /// What came of a pick, before the file is read.
    enum Answer: Equatable, Sendable {
        case picked(URL)
        case cancelled
        /// The picker did not appear within the patience, and nothing presented it.
        case notShown
    }

    /// How long the picker may take to appear.
    private let patience: Duration
    private var done: CheckedContinuation<Answer, Never>?
    /// The ask was cancelled before the picker was shown: it never is.
    private var closed = false
    /// The picker appeared: the watchdog has nothing more to watch.
    private var appeared = false

    /// A watch that gives the picker `patience` to appear: 15 seconds on iOS.
    init(patience: Duration = .seconds(15)) {
        self.patience = patience
    }

    /// Shows the picker with `present`, answering `done` once. If the picker has not appeared
    /// (`appear`) when the patience runs out and `presented` says nothing presents it, the answer
    /// is `notShown`.
    func show(
        _ done: CheckedContinuation<Answer, Never>, present: () -> Void, presented: @escaping @MainActor () -> Bool
    ) {
        self.done = done
        if closed { return give(.cancelled) }
        present()
        Task { @MainActor [weak self, patience] in
            try? await Task.sleep(for: patience)
            guard let self, !appeared, !presented() else { return }
            give(.notShown)
        }
    }

    /// The picker is on screen.
    func appear() {
        appeared = true
    }

    /// The ask was cancelled: the picker goes (`dismiss`, if it was shown), and the answer is
    /// `cancelled`.
    func close(dismiss: () -> Void) {
        closed = true
        guard done != nil else { return }
        dismiss()
        give(.cancelled)
    }

    /// The first answer resumes the ask; UIKit can report a dismissal after it, which is dropped.
    func give(_ answer: Answer) {
        done?.resume(returning: answer)
        done = nil
    }
}
