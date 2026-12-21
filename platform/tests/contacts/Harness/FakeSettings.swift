// The Settings app for tests: it counts the times this app's page was opened.

@MainActor
final class FakeSettings: SettingsService {
    private(set) var opens = 0

    func open() {
        opens += 1
    }
}
