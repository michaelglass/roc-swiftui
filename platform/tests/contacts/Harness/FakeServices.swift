// Fake services, for a test to hand `RocApp`: the ones its app uses, and no others.

extension Services {
    /// The services given; the rest left out.
    static func fake(
        addressBook: Linked<any AddressBookService> = .left,
        settings: Linked<any SettingsService> = .left,
        fileImport: Linked<any FileImportService> = .left,
        storage: Linked<any StorageService> = .left,
        dates: Linked<any DatesService> = .left,
        notifications: Linked<any NotificationsService> = .left,
        http: Linked<any HttpService> = .left,
        native: @escaping @MainActor (String) -> (any NativeService)? = { _ in nil }
    ) -> Services {
        Services(
            addressBook: addressBook, settings: settings, fileImport: fileImport, storage: storage,
            dates: dates, notifications: notifications, http: http,
            native: native)
    }
}
