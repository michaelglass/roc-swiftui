// A file the person picks on iOS, through UIKit's document picker: the Files app's places (iCloud
// Drive, On My iPhone, connected servers and drives; an AirDropped file only once saved to Files).
// No Info.plist key: picking is the permission. The picker hands back a security-scoped URL, which
// `FileReading` reads whole and gives up. The same reading serves a file opened into the app
// (AirDrop, which on an iPhone asks which app opens what it receives; the Share sheet; "Open in").
// On a Mac the picker is the open panel, and the rest is the same.
import SwiftUI
import UniformTypeIdentifiers

extension LiveFileImport {
    /// Reads a file opened into the app, inside its security-scoped access (a file opened in place)
    /// or from the copy iOS put in the app's `Documents/Inbox`, which is removed once read: the app
    /// owns it, and nothing else would.
    func open(_ url: URL) async -> FileImport.Opened {
        await Task.detached {
            let read = FileReading.read(url)
            if FileReading.inInbox(url, documents: URL.documentsDirectory) {
                try? FileManager.default.removeItem(at: url)
            }
            return switch read {
            case .file(let name, let bytes): .received(bytes: bytes, name: name)
            case .unreadable(let why): .unreadable(why)
            }
        }.value
    }
}

#if os(iOS)
    /// The document picker through UIKit, shown over what `presenter` gives at the moment of asking.
    @MainActor
    final class LiveFileImport: FileImportService {
        private let presenter: @MainActor () -> UIViewController?

        /// A picker shown over `presenter`'s view controller, asked for each time a file is asked for
        /// (the screen may have changed since launch).
        init(presenter: @escaping @MainActor () -> UIViewController?) {
            self.presenter = presenter
        }

        /// A picker shown over the frontmost view controller of the scene in the foreground: its key
        /// window's root, or whatever that presents on top.
        static func overForegroundScene() -> LiveFileImport {
            LiveFileImport {
                let scene = UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }
                    .first { $0.activationState == .foregroundActive }
                var top = scene?.keyWindow?.rootViewController
                while let shown = top?.presentedViewController { top = shown }
                return top
            }
        }

        /// Shows the picker for one file of any kind, then reads the file picked. A picker that cannot
        /// be shown (no screen in the foreground, or its view controller off screen, coming, going or
        /// already presenting) answers `Unreadable` at once, and one that has not appeared 15 seconds
        /// later, with nothing presenting it, answers `Unreadable("the picker did not appear")`
        /// (`PickerWatch`); a picker whose ask is cancelled (the app went) is closed and answers
        /// `Cancelled`.
        func pick() async -> FileImport.Outcome {
            guard let over = presenter(), Self.free(over) else {
                return .unreadable("no screen free to show the file picker over")
            }
            let picker = ShownPicker(forOpeningContentTypes: [.item], asCopy: false)
            picker.allowsMultipleSelection = false
            let watch = PickerWatch()
            let delegate = PickerDelegate(watch)
            picker.delegate = delegate
            picker.presentationController?.delegate = delegate
            picker.appeared = { watch.appear() }
            let answer = await withTaskCancellationHandler {
                await withCheckedContinuation { (done: CheckedContinuation<PickerWatch.Answer, Never>) in
                    watch.show(done, present: { over.present(picker, animated: true) }) {
                        picker.presentingViewController != nil
                    }
                }
            } onCancel: {
                Task { @MainActor in watch.close { picker.dismiss(animated: true) } }
            }
            // The delegate lives as long as the ask: the picker holds it weakly.
            withExtendedLifetime(delegate) {}
            switch answer {
            case .picked(let url):
                return switch await Task.detached(operation: { FileReading.read(url) }).value {
                case .file(let name, let bytes): .picked(bytes: bytes, name: name)
                case .unreadable(let why): .unreadable(why)
                }
            case .cancelled: return .cancelled
            case .notShown: return .unreadable("the picker did not appear")
            }
        }

        /// Whether `over` can show a picker now: on screen, not coming or going, showing nothing else.
        private static func free(_ over: UIViewController) -> Bool {
            over.viewIfLoaded?.window != nil && !over.isBeingPresented && !over.isBeingDismissed
                && over.presentedViewController == nil
        }
    }

    /// The document picker, saying when it is on screen.
    private final class ShownPicker: UIDocumentPickerViewController {
        /// Called once the picker has appeared.
        var appeared: () -> Void = {}

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            appeared()
        }
    }

    /// The picker's reports, passed to its watch: the URL picked, or none when the person cancels or
    /// swipes the picker away. The ask's own frame holds this; the picker holds it weakly.
    @MainActor
    private final class PickerDelegate: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
        private let watch: PickerWatch

        init(_ watch: PickerWatch) {
            self.watch = watch
            super.init()
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            watch.give(urls.first.map(PickerWatch.Answer.picked) ?? .cancelled)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            watch.give(.cancelled)
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            watch.give(.cancelled)
        }
    }
#else

    /// The open panel through AppKit, a window of its own.
    @MainActor
    final class LiveFileImport: FileImportService {
        /// The open panel, over whatever shows.
        static func overForegroundScene() -> LiveFileImport { LiveFileImport() }

        /// Shows the panel for one file of any kind, then reads the file picked.
        func pick() async -> FileImport.Outcome {
            let panel = NSOpenPanel()
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            guard await panel.begin() == .OK, let url = panel.url else { return .cancelled }
            return switch await Task.detached(operation: { FileReading.read(url) }).value {
            case .file(let name, let bytes): .picked(bytes: bytes, name: name)
            case .unreadable(let why): .unreadable(why)
            }
        }
    }
#endif
