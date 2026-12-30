// What Roc calls to keep a service in the app (platform/Uses.roc). Each does nothing: the call itself is what
// scripts/services.sh reads from the app's archive.

/// The platform's hosted functions.
enum RocHosted: RocHostedFunctions {
    /// The app uses the address book.
    static func usesAddressBook() {}
    /// The app uses the Settings app.
    static func usesSettings() {}
    /// The app uses files picked or opened into it.
    static func usesFileImport() {}
    /// The app uses what it keeps between launches.
    static func usesStorage() {}
    /// The app uses today's date.
    static func usesDates() {}
    /// The app uses notifications.
    static func usesNotifications() {}
    /// The app uses the web.
    static func usesHttp() {}
}
