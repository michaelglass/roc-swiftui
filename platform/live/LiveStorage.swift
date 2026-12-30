// What the app keeps between launches: a file for each name, in one folder of the app's own.
// Foundation only, so the Mac harness saves and loads real files through it.
import Foundation

/// Storage in files.
@MainActor
final class LiveStorage: StorageService {
    private let folder: URL

    /// Storage in `folder`, made at the first save. By default `Storage` in the app's Application
    /// Support, which iOS backs up and the Files app does not show.
    init(folder: URL = .applicationSupportDirectory.appending(path: "Storage", directoryHint: .isDirectory)) {
        self.folder = folder
    }

    /// The bytes last saved under `name`, read off the main thread.
    func load(_ name: String) async -> Storage.Loaded {
        let file = file(name)
        return await Task.detached {
            do {
                return .loaded([UInt8](try Data(contentsOf: file)))
            } catch CocoaError.fileReadNoSuchFile {
                return .nothingSaved
            } catch {
                return .unreadable(error.localizedDescription)
            }
        }.value
    }

    /// Writes `bytes` beside the file and then puts them in its place, off the main thread. The
    /// write is a detached task, so it finishes though the app that asked has gone.
    func save(_ bytes: [UInt8], as name: String) async -> Storage.Saved {
        let (folder, file) = (folder, file(name))
        return await Task.detached {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try Data(bytes).write(to: file, options: .atomic)
                return .saved
            } catch {
                return .unsaved(error.localizedDescription)
            }
        }.value
    }

    /// The file for `name`. Every byte but a lowercase ASCII letter, a digit, `-` and `_` is
    /// written as `%` and its hex, so no name reaches outside the folder and two names never share
    /// a file, on a disk that ignores case (the simulator's) too.
    private func file(_ name: String) -> URL {
        let safe = name.utf8.map { byte in
            switch byte {
            case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "0")...UInt8(ascii: "9"),
                UInt8(ascii: "-"), UInt8(ascii: "_"):
                String(UnicodeScalar(byte))
            default: String(format: "%%%02x", Int(byte))
            }
        }.joined()
        return folder.appending(path: safe + ".saved", directoryHint: .notDirectory)
    }
}
