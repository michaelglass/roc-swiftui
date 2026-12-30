// The Settings app: on iOS this app's page, through UIKit's settings URL; on a Mac, which has no page
// for each app, the privacy page of System Settings, where what an app was denied can be allowed.
import SwiftUI

/// The system's settings.
@MainActor
final class LiveSettings: SettingsService {
    /// Opens the page where the person can change what they allowed.
    func open() {
        // Each a URL on every version: Apple's own constant, and System Settings' scheme.
        #if os(iOS)
            UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
        #else
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy")!)
        #endif
    }
}
