// The words iOS shows when a service asks the person, which the app's Info.plist must hold for
// every service it declares (`program.services`). iOS ends an app that asks without them, with a
// privacy crash that names no line of the app's, so `TreeApp` checks them at launch instead.

extension Service {
    /// The Info.plist keys whose words iOS shows when this service asks the person: none for a
    /// service that asks nothing of the person.
    var usageKeys: [String] {
        switch self {
        case .addressBook: ["NSContactsUsageDescription"]
        case .settings: []
        }
    }

    /// The keys `services` read that `info` (an app's Info.plist) does not hold as words.
    static func missingUsage(_ services: [Service], in info: [String: Any]) -> [String] {
        // A boundary: Info.plist is a property list, read at run time.
        services.flatMap(\.usageKeys).filter { key in
            guard let words = info[key] as? String else { return true }
            return words.isEmpty
        }
    }
}
