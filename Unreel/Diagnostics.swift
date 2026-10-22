import Foundation

// Temporary crash diagnostics, switched in Settings → Unreel (Settings.bundle).
// Settings.bundle default values aren't written to UserDefaults, so fallbacks live here.
enum Diagnostics {
    enum HostMode: String {
        case viewController
        case view
        case uiKitRoot
    }

    static let defaultStartURL = URL(string: "https://www.instagram.com/")!

    static var hostMode: HostMode {
        UserDefaults.standard.string(forKey: "diag.hostMode").flatMap(HostMode.init) ?? .viewController
    }

    static var injectsPageDidDraw: Bool {
        UserDefaults.standard.object(forKey: "diag.injectPageDidDraw") as? Bool ?? true
    }

    static var automaticContentInset: Bool {
        UserDefaults.standard.object(forKey: "diag.automaticContentInset") as? Bool ?? false
    }

    static var startURL: URL {
        guard
            let text = UserDefaults.standard.string(forKey: "diag.startURL")?.trimmingCharacters(in: .whitespaces),
            let url = URL(string: text),
            url.scheme == "https" || url.scheme == "http"
        else {
            return defaultStartURL
        }
        return url
    }
}
