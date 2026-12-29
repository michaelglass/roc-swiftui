// Every service a fake, for a test to hand `RocApp` with its own in place of the ones it is about.

extension Services {
    /// Fakes, but for the services given.
    static func fake(
        addressBook: @autoclosure @escaping @MainActor () -> any AddressBookService = FakeAddressBook(.denied),
        settings: @autoclosure @escaping @MainActor () -> any SettingsService = FakeSettings(),
        fileImport: @autoclosure @escaping @MainActor () -> any FileImportService = FakeFileImport(),
        storage: @autoclosure @escaping @MainActor () -> any StorageService = FakeStorage(),
        dates: @autoclosure @escaping @MainActor () -> any DatesService = FakeDates(),
        notifications: @autoclosure @escaping @MainActor () -> any NotificationsService = FakeNotifications(),
        http: @autoclosure @escaping @MainActor () -> any HttpService = FakeHttp()
    ) -> Services {
        Services(
            addressBook: addressBook(), settings: settings(), fileImport: fileImport(), storage: storage(),
            dates: dates(), notifications: notifications(), http: http())
    }
}
