// The Settings app on iOS: this app's page, through UIKit's settings URL.
import UIKit

/// The Settings app through UIKit.
@MainActor
final class LiveSettings: SettingsService {
    /// Opens this app's page in the Settings app.
    func open() {
        // Apple's own constant, a URL on every iOS.
        UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
    }
}
