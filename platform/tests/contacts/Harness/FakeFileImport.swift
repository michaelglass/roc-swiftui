// A file picker for tests: each pick answers as the test says, at once, or is left up for good;
// each is counted. A file opened into the app is answered as the test says, and its URL kept.
import Foundation

@MainActor
final class FakeFileImport: FileImportService {
    /// How the person meets the picker: picks, cancels or meets an unreadable file (`outcome`),
    /// or leaves it up for good.
    enum Picker {
        case answered(FileImport.Outcome)
        case leftUp
    }

    let picker: Picker
    /// The pickers left up, until their ask is cancelled (the app went), which closes them.
    private var waiting: [CheckedContinuation<FileImport.Outcome, Never>] = []
    private(set) var picks = 0
    /// The pickers closed because their ask was cancelled.
    private(set) var closed = 0

    /// What a file opened into the app reads as.
    let opening: FileImport.Opened
    /// The URLs of the files opened into the app, in order.
    private(set) var opened: [URL] = []

    init(_ picker: Picker = .answered(.cancelled), opening: FileImport.Opened = .unreadable("no file")) {
        self.picker = picker
        self.opening = opening
    }

    func open(_ url: URL) async -> FileImport.Opened {
        opened.append(url)
        return opening
    }

    func pick() async -> FileImport.Outcome {
        picks += 1
        switch picker {
        case .answered(let outcome): return outcome
        case .leftUp:
            return await withTaskCancellationHandler {
                await withCheckedContinuation { waiting.append($0) }
            } onCancel: {
                Task { @MainActor in self.close() }
            }
        }
    }

    /// Closes every picker left up, as `LiveFileImport` does when its ask is cancelled.
    private func close() {
        for picker in waiting {
            closed += 1
            picker.resume(returning: .cancelled)
        }
        waiting = []
    }
}
