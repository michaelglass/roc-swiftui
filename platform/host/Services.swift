// The native services an app is started with: the platform's, each in this build or left out of it, and
// the app's own.

/// A native service in this build, or left out because the app's Roc uses none of it.
enum Linked<Made> {
    /// In the app.
    case made(Made)
    /// Not in the app.
    case left

    /// The service. Roc asks for none the app was built without, unless its archive is newer than the
    /// services it was built with, which stops the app.
    var service: Made {
        switch self {
        case .made(let made): made
        case .left:
            fatalError(
                "the app was built without \(Made.self): run scripts/services.sh on its archive, and build it again")
        }
    }

    /// Whether it is in the app.
    fileprivate var isIn: Bool {
        switch self {
        case .made: true
        case .left: false
        }
    }
}

/// The native services an app is started with, in alphabetical order; one not given is left out.
/// `live()`, the phone's own, is written for each app by scripts/services.sh, with the ones its Roc uses;
/// tests hand fakes. They are made before the app starts, not at the first effect: a notification an
/// earlier run set may be due before this one asks anything.
@MainActor
struct Services {
    /// The address book: the contacts, and access to them.
    var addressBook: Linked<any AddressBookService> = .left
    /// Today's date.
    var dates: Linked<any DatesService> = .left
    /// A file the person picks.
    var fileImport: Linked<any FileImportService> = .left
    /// Requests over the web.
    var http: Linked<any HttpService> = .left
    /// What the phone shows at a time the app sets.
    var notifications: Linked<any NotificationsService> = .left
    /// The Settings app, at this app's page.
    var settings: Linked<any SettingsService> = .left
    /// What the app keeps between launches.
    var storage: Linked<any StorageService> = .left
    /// Makes the app's own service of a name; `nil` for a name it has none for.
    var native: @MainActor (String) -> (any NativeService)? = { _ in nil }

    /// The platform's services in this build.
    var uses: [Service] {
        Service.allCases.filter { service in
            switch service {
            case .addressBook: addressBook.isIn
            case .dates: dates.isIn
            case .fileImport: fileImport.isIn
            case .http: http.isIn
            case .notifications: notifications.isIn
            case .settings: settings.isIn
            case .storage: storage.isIn
            }
        }
    }
}

/// The app's own services, by the names its Roc gives them: each made, and its Info.plist words checked,
/// when it is first asked for, and kept.
@MainActor
final class OwnServices {
    private var made: [String: any NativeService] = [:]
    private let make: @MainActor (String) -> (any NativeService)?
    private let plist: InfoPlist

    /// None made yet; `make` makes each.
    init(_ make: @escaping @MainActor (String) -> (any NativeService)?, plist: InfoPlist) {
        self.make = make
        self.plist = plist
    }

    /// The service `name`, which the app's Swift must have.
    subscript(name: String) -> any NativeService {
        if let service = made[name] { return service }
        guard let service = make(name) else {
            fatalError("the app's Roc uses its own service \"\(name)\", which its Swift does not have")
        }
        do throws(InfoPlist.Mistake) { try plist.check(words: service.usageKeys) } catch { error.stop() }
        made[name] = service
        return service
    }
}
