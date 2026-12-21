// A file read whole for Roc, wherever it came from (the picker, or a file opened into the app):
// inside its security-scoped access, which is given up once it is read, and through a file
// coordinator, so a file in iCloud Drive not yet on the phone is downloaded first. Foundation
// only, so the Mac harness reads real files through it.
import Foundation

/// Reads one file whole, refusing what cannot be read as one: a package or a folder, and a file
/// over `limit`.
enum FileReading {
    /// The largest file read: 50 MiB. The bytes go to Roc in one turn, held once by Swift and once
    /// by Roc while they cross, so a larger file could cost the app its memory, which iOS ends it
    /// for.
    static let limit = 50 << 20

    /// A file read: its name and every byte, or why not.
    enum Read: Equatable, Sendable {
        case file(name: String, bytes: [UInt8])
        case unreadable(String)
    }

    /// The file at `url`, read inside its security-scoped access (when it has one) and through a
    /// coordinator.
    nonisolated static func read(_ url: URL, limit: Int = limit) -> Read {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // The coordinator either reads (the block runs) or says why it could not (the error is set).
        var coordinated: NSError?
        var read: Read?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinated) { at in
            read = contents(at, name: url.lastPathComponent, limit: limit)
        }
        return read ?? .unreadable(coordinated?.localizedDescription ?? "the file could not be reached")
    }

    /// Whether `url` is a copy iOS put in the app's `Documents/Inbox` (a file opened into an app
    /// that does not open files in place), which the app owns and removes once read. Both sides are
    /// compared with their symlinks resolved: iOS hands a URL under `/private/var` while the app's
    /// own directories are under `/var`, the same place by a symlink.
    nonisolated static func inInbox(_ url: URL, documents: URL) -> Bool {
        let inbox = documents.appending(path: "Inbox", directoryHint: .isDirectory)
        return url.resolvingSymlinksInPath().standardizedFileURL.deletingLastPathComponent().path
            == inbox.resolvingSymlinksInPath().standardizedFileURL.path
    }

    /// The bytes at `url`, read straight into the array that goes to Roc: no copy in between.
    nonisolated private static func contents(_ url: URL, name: String, limit: Int) -> Read {
        let values: URLResourceValues
        do {
            values = try url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .fileSizeKey])
        } catch {
            return .unreadable(error.localizedDescription)
        }
        // A package (a .pages or .rtfd document) is a folder iOS shows as one file.
        if values.isPackage == true || values.isDirectory == true {
            return .unreadable("\(name) is a package or a folder, not one file: it cannot be read whole")
        }
        guard let size = values.fileSize else { return .unreadable("\(name) has no size iOS can tell") }
        if size > limit {
            return .unreadable("too large: \(name) is \(size) bytes, over the limit of \(limit)")
        }
        let descriptor = open(url.path, O_RDONLY)
        guard descriptor >= 0 else { return .unreadable(String(cString: strerror(errno))) }
        defer { close(descriptor) }
        var failed: Int32?
        // One byte more than the size, to hear a file that grew while it was read.
        let bytes = [UInt8](unsafeUninitializedCapacity: size + 1) { buffer, count in
            count = 0
            while count < buffer.count, let start = buffer.baseAddress {
                let got = Darwin.read(descriptor, start + count, buffer.count - count)
                if got > 0 {
                    count += got
                } else if got == 0 {
                    return
                } else if errno != EINTR {
                    failed = errno
                    return
                }
            }
        }
        if let failed { return .unreadable(String(cString: strerror(failed))) }
        if bytes.count > size { return .unreadable("\(name) grew while it was read") }
        return .file(name: name, bytes: bytes)
    }
}
