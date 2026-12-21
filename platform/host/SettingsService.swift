/// The Settings app, as the generic host asks it (`TreeApp.perform`): it opens this app's page,
/// where the person can change what they allowed. The live one is `LiveSettings` (iOS); tests hand
/// a fake.
@MainActor
protocol SettingsService {
    /// Opens this app's page in the Settings app. Nothing comes back: the person returns when
    /// they will.
    func open()
}
