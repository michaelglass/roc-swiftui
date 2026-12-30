// The live services of an app put together without Xcode (scripts/ready-mac.sh): the Swift was compiled before
// the app was written, with every service in it. scripts/app.sh writes the ones the app's Roc uses in its
// Info.plist, under `RocServices`; the app is started with those.
import Foundation

extension Services {
    /// The live services this app uses, each made as the app starts. `native` makes the services the app
    /// brings itself.
    static func live(native: @escaping @MainActor (String) -> (any NativeService)? = { _ in nil }) -> Services {
        let uses = Service.written(in: Bundle.main)
        return Services(
            addressBook: uses.contains(.addressBook) ? .made(LiveAddressBook()) : .left,
            dates: uses.contains(.dates) ? .made(LiveDates()) : .left,
            fileImport: uses.contains(.fileImport) ? .made(LiveFileImport()) : .left,
            http: uses.contains(.http) ? .made(LiveHttp()) : .left,
            notifications: uses.contains(.notifications) ? .made(LiveNotifications()) : .left,
            settings: uses.contains(.settings) ? .made(LiveSettings()) : .left,
            storage: uses.contains(.storage) ? .made(LiveStorage()) : .left,
            native: native)
    }
}

extension Service {
    /// The services an app's Info.plist says its Roc uses; the app stops if it does not say, or names one
    /// there is none of.
    fileprivate static func written(in bundle: Bundle) -> Set<Service> {
        // A boundary: a property list, whose values have no types.
        guard let names = bundle.object(forInfoDictionaryKey: "RocServices") as? [String] else {
            fatalError("the app's Info.plist has no RocServices: build it with `roc-swiftui build-mac`")
        }
        return Set(
            names.map { name in
                guard let service = Service(rawValue: name) else {
                    fatalError("the app uses \(name), a service this release does not have")
                }
                return service
            })
    }
}
