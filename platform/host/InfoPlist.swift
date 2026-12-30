// The app's Info.plist, read once at launch into what the host needs of it, and the launch checks made
// against it. iOS ends an app that asks the person without the words it shows, with a privacy crash that
// names no line of the app's; so the app stops at launch instead, naming the key.
import UniformTypeIdentifiers

/// What the host needs of an Info.plist. Made only from the whole property list, which goes no further.
struct InfoPlist {
    /// The keys that hold words.
    private let worded: Set<String>
    /// The types of file the app says it opens (`CFBundleDocumentTypes`'s `LSItemContentTypes`).
    let documentTypes: [String]

    /// Reads `list`. Throws for a document type declared only by extension (`CFBundleTypeExtensions`, with
    /// no `LSItemContentTypes`), which cannot be matched against the types an app takes.
    init(_ list: [String: Any]) throws(Mistake) {
        // A boundary: a property list's values are of any type.
        worded = Set(list.filter { ($0.value as? String)?.isEmpty == false }.keys)
        var types: [String] = []
        for entry in list["CFBundleDocumentTypes"] as? [[String: Any]] ?? [] {
            guard let of = entry["LSItemContentTypes"] as? [String], !of.isEmpty else {
                let name = entry["CFBundleTypeName"] as? String ?? "an entry"
                throw Mistake(
                    "CFBundleDocumentTypes: \(name) is declared by extension only: declare its LSItemContentTypes")
            }
            types += of
        }
        documentTypes = types
    }

    /// Throws, naming them, if any of `keys` holds no words.
    func check(words keys: [String]) throws(Mistake) {
        let missing = keys.filter { !worded.contains($0) }
        if !missing.isEmpty {
            throw Mistake("has no \(missing.joined(separator: ", ")): add the words iOS shows when the app asks")
        }
    }

    /// What is wrong with an Info.plist.
    struct Mistake: Error, Equatable {
        /// What, after "Info.plist".
        let what: String

        fileprivate init(_ what: String) { self.what = what }

        /// Stops the app, saying it.
        func stop() -> Never { fatalError("Info.plist \(what)") }
    }
}

/// A native service the platform offers.
enum Service: String, CaseIterable {
    case addressBook, dates, fileImport, http, notifications, settings, storage

    /// The Info.plist keys whose words iOS shows when this service asks the person: none for a
    /// service that asks nothing of the person.
    var usageKeys: [String] {
        switch self {
        case .addressBook: ["NSContactsUsageDescription"]
        // The clock asks nothing.
        case .dates: []
        // Picking a file is the permission: the picker asks nothing of its own.
        case .fileImport: []
        // The web asks nothing.
        case .http: []
        // iOS's prompt has words of its own.
        case .notifications: []
        case .settings: []
        // The app's own files ask nothing of the person.
        case .storage: []
        }
    }
}

/// What an app does with a file opened into it: refuses it (`program.opening` is `Closed`), or
/// takes it.
enum Opening {
    case closed
    case takes

    /// What an app taking files of the types `taken` (`program.opening`) does, if they are those its
    /// Info.plist declares. Throws, naming each type that differs: one taken and not declared (iOS would
    /// never offer the app one), or declared and not taken (iOS would offer the app files it
    /// ignores). A declared type is taken when it is a taken type or conforms to one (`public.vcard` is
    /// taken by an app taking `public.text`); a taken type is declared when one declared type is it or
    /// conforms to it. UTIs are compared as iOS compares them, ignoring case.
    init(taken: [String], in plist: InfoPlist) throws(InfoPlist.Mistake) {
        let declared = plist.documentTypes
        let mismatches =
            taken.filter { wanted in !declared.contains { Self.conforms($0, to: wanted) } }
            .map { "\($0) is taken but not declared" }
            + declared.filter { offered in !taken.contains { Self.conforms(offered, to: $0) } }
            .map { "\($0) is declared but not taken" }
        if !mismatches.isEmpty {
            throw InfoPlist.Mistake(
                "CFBundleDocumentTypes do not match program.opening: " + mismatches.joined(separator: "; "))
        }
        self = taken.isEmpty ? .closed : .takes
    }

    /// Whether files of type `identifier` are files of type `wanted`: the same UTI, ignoring case,
    /// or one that conforms to it. A UTI the system does not know is only itself.
    private static func conforms(_ identifier: String, to wanted: String) -> Bool {
        if identifier.lowercased() == wanted.lowercased() { return true }
        guard let type = UTType(identifier), let wantedType = UTType(wanted) else { return false }
        return type.conforms(to: wantedType)
    }
}
