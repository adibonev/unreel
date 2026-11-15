import Foundation

// Unreel's website (site/ in this repo, on Vercel; owner, 2026-11-15): the Privacy Policy and Support pages
// in the app's language (English at the root, the others under /bg/, /de/, /es/, /fr/, /pt-BR/), and
// Apple's standard EULA as the Terms of Use.
enum SiteLinks {
    static let base = URL(string: "https://unreelapp.vercel.app")!
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    static var privacyPolicy: URL { page("privacy") }
    static var support: URL { page("support") }

    private static let siteLanguages: Set<String> = ["bg", "de", "es", "fr", "pt-BR"]

    private static func page(_ name: String) -> URL {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        let path = siteLanguages.contains(language) ? "\(language)/\(name)" : name
        return base.appending(path: path)
    }
}
