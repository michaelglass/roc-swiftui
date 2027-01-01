// Which services an app put together without Xcode uses (scripts/ready-mac.sh): its Swift was compiled before
// the app was written, with every service in it. scripts/app.sh writes the ones the app's Roc uses in its
// Info.plist, under `RocServices`, and `Services.live()` (scripts/services.sh ready) makes those.
import Foundation

extension Service {
    /// The services an app's Info.plist says its Roc uses; the app stops if it does not say, or names one
    /// there is none of.
    static func written(in bundle: Bundle) -> Set<Service> {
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
