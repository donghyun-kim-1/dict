import Foundation

/// User-facing strings. The English text doubles as the lookup key, so a build
/// without the app bundle's translations still shows readable English.
enum Text {
    static var appName: String {
        NSLocalizedString("Naver Dictionary", comment: "Name of the app")
    }

    static var about: String {
        String(format: NSLocalizedString("About %@", comment: "Menu item and window title; %@ is the app name"), appName)
    }

    static var preferences: String {
        NSLocalizedString("Preferences", comment: "Menu item and window title")
    }

    static var quit: String {
        String(format: NSLocalizedString("Quit %@", comment: "Menu item and button; %@ is the app name"), appName)
    }

    static func version(_ number: String) -> String {
        String(format: NSLocalizedString("Version %@", comment: "About window; %@ is the version number"), number)
    }

    static var launchAtLogin: String {
        NSLocalizedString("Launch at login", comment: "Preferences row label")
    }

    static var loginItemNeedsApproval: String {
        NSLocalizedString(
            "Waiting for approval in System Settings. Click to open it.",
            comment: "Tooltip of the warning next to the launch-at-login switch"
        )
    }
}
