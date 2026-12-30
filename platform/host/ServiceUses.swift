// What Roc calls of the host. Most keep a service in the app (platform/Uses.roc) and do nothing: the call
// itself is what scripts/services.sh reads from the app's archive.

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

    /// Whether two lazy parts of the view are drawn from the same data (platform/Same.roc). A debug build
    /// has Roc draw the part all the same, and stop if it is not what it was.
    static func sameMemory(_ one: RocBox, _ other: RocBox) -> Roc_SameMemoryResult {
        #if DEBUG
            let kept = SameMemoryResult.Told.keptAndChecked
        #else
            let kept = SameMemoryResult.Told.kept
        #endif
        let told = LazyParts.same(one, other) ? kept : .moved
        return Roc_SameMemoryResult(one: one, other: other, told: told.makeRoc())
    }
}
