// Every service the phone's own, for an app's start.

extension Services {
    /// The live services: each made only if the app uses it. An app with one of its own hands
    /// `Services(…)` that one and the live others. `native` makes the services the app brings
    /// itself (`Service.Native`).
    static func live(native: @escaping @MainActor (String) -> (any NativeService)? = { _ in nil }) -> Services {
        Services(
            addressBook: LiveAddressBook(), settings: LiveSettings(),
            fileImport: LiveFileImport.overForegroundScene(), storage: LiveStorage(),
            dates: LiveDates(), notifications: LiveNotifications(), http: LiveHttp(),
            native: native)
    }
}
