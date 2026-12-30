// The words iOS shows when a service asks the person, which the app's Info.plist must hold for
// every service in it (`Services.uses`). iOS ends an app that asks without them, with a
// privacy crash that names no line of the app's, so `RocApp` checks them at launch instead.
import UniformTypeIdentifiers

/// A native service the platform offers.
enum Service: CaseIterable {
    case addressBook, settings, fileImport, storage, dates, notifications, http

    /// The Info.plist keys whose words iOS shows when this service asks the person: none for a
    /// service that asks nothing of the person.
    var usageKeys: [String] {
        switch self {
        case .addressBook: ["NSContactsUsageDescription"]
        case .settings: []
        // Picking a file is the permission: the picker asks nothing of its own.
        case .fileImport: []
        // The app's own files ask nothing of the person.
        case .storage: []
        // The clock asks nothing.
        case .dates: []
        // iOS's prompt has words of its own.
        case .notifications: []
        // The web asks nothing.
        case .http: []
        }
    }

    /// The keys `services` read that `info` (an app's Info.plist) does not hold as words.
    static func missingUsage(_ services: [Service], in info: [String: Any]) -> [String] {
        missing(services.flatMap(\.usageKeys), in: info)
    }

    /// The `keys` that `info` does not hold as words.
    static func missing(_ keys: [String], in info: [String: Any]) -> [String] {
        // A boundary: Info.plist is a property list, read at run time.
        keys.filter { key in
            guard let words = info[key] as? String else { return true }
            return words.isEmpty
        }
    }
}

extension FileImport {
    /// How the file types `taken` (`program.opening`) differ from those `info` (an app's
    /// Info.plist) declares in `CFBundleDocumentTypes`: each taken and not declared (iOS would
    /// never offer the app one), each declared and not taken (iOS would offer the app files it
    /// ignores), and each entry declaring its files only by extension (`CFBundleTypeExtensions`,
    /// with no `LSItemContentTypes`), which this cannot match against UTIs and so refuses. A
    /// declared type is taken when it is a taken type or conforms to one (`public.vcard` is taken
    /// by an app taking `public.text`); a taken type is declared when one declared type is it or
    /// conforms to it. UTIs are compared as iOS compares them, ignoring case. None when they match.
    static func documentTypeMismatches(_ taken: [String], in info: [String: Any]) -> [String] {
        // A boundary: Info.plist is a property list, read at run time.
        let documentTypes = info["CFBundleDocumentTypes"] as? [[String: Any]] ?? []
        let byExtension = documentTypes.compactMap { entry -> String? in
            guard (entry["LSItemContentTypes"] as? [String] ?? []).isEmpty else { return nil }
            let name = entry["CFBundleTypeName"] as? String ?? "an entry"
            return "\(name) is declared by extension only: declare its LSItemContentTypes"
        }
        let declared = documentTypes.flatMap { $0["LSItemContentTypes"] as? [String] ?? [] }
        return taken.filter { wanted in !declared.contains { conforms($0, to: wanted) } }
            .map { "\($0) is taken but not declared" }
            + declared.filter { offered in !taken.contains { conforms(offered, to: $0) } }
            .map { "\($0) is declared but not taken" } + byExtension
    }

    /// Whether files of type `identifier` are files of type `wanted`: the same UTI, ignoring case,
    /// or one that conforms to it. A UTI the system does not know is only itself.
    private static func conforms(_ identifier: String, to wanted: String) -> Bool {
        if identifier.lowercased() == wanted.lowercased() { return true }
        guard let type = UTType(identifier), let wantedType = UTType(wanted) else { return false }
        return type.conforms(to: wantedType)
    }
}
