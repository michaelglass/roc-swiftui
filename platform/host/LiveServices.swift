// Every service the phone's own, for an app's start.

extension Services {
    /// The live services: each made only if the app uses it. An app with one of its own hands
    /// `Services(…)` that one and the live others.
    static func live() -> Services {
        Services(
            addressBook: LiveAddressBook(), settings: LiveSettings(),
            fileImport: LiveFileImport.overForegroundScene(), storage: LiveStorage(),
            dates: LiveDates(), notifications: LiveNotifications(), http: LiveHttp())
    }
}
