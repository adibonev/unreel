import CryptoKit
import Foundation
import WebKit

// Loads the bundled filters.json once and applies it to every tab's web view:
// content rules (WKContentRuleList), the CSS + observer script, and the route rules.
@MainActor
final class FilterEngine {
    // FilterScript.js posts {type: "leave", path} here, in the .defaultClient content world.
    static let messageName = "unreelFilter"

    private struct FilterFile: Decodable {
        struct Routes: Decodable {
            let allow: [String]
            let block: [String]
            let blockedSchemes: [String]
            let blockedHosts: [String]
            // Blocked while the PIN toggle of that name is off.
            let pinToggleBlock: [String: [String]]
        }

        let css: [ScriptConfig.Rule]
        let observer: [ScriptConfig.ObserverRule]
        let routes: Routes
    }

    // What FilterScript.js receives as `config`.
    private struct ScriptConfig: Codable {
        struct Rule: Codable {
            let id: String
            let selector: String
            // CSS rules only; defaults to "display: none !important;".
            var declarations: String?
            // CSS rules only: keep a 1px slot in the layout instead of display:none (list items).
            var collapse: Bool?
            // CSS rules only: the rule is active only on pages whose path matches (fewer :has()
            // selectors for WebKit to re-check on every DOM change).
            var path: String?
            // The PIN toggle (Phase 5) that lifts the rule while it's on.
            var pinToggle: String?
        }

        struct ObserverRule: Codable {
            let id: String
            let selector: String
            let action: String
            let path: String?
            let pinToggle: String?
            // "click" only: click while this selector matches.
            let when: String?
            // "toProfile" only: the post around the avatar, whose profile link a tap opens instead.
            let container: String?
            // "markSuggested" only: a post's header row (avatar, name, "…"), from the post.
            let header: String?
            // "yourStory" only: the story tray (searched instead of the whole page), Instagram's "+"
            // (Post / Story) menu button, its story upload input, and Instagram's own "Your story"
            // item (when it's there, ours steps aside).
            let tray: String?
            let menu: String?
            let upload: String?
            let nativeItem: String?
            // "ownStory" only: your profile avatar without an active story (`selector` = with one).
            let none: String?
        }

        let css: [Rule]
        let observer: [ObserverRule]
        let contentRuleSelectors: [Rule]
        let measure: Bool
        let yourStoryLabel: String
        // Instagram's login pages, where the script stops at its first line (see FilterEngine.authPaths).
        let authPathPattern: String
    }

    let ruleList: WKContentRuleList?
    let userScript: WKUserScript
    // All CSS and observer rule ids, including ones turned off by a debug switch.
    let ruleIDs: [String]

    private let allowedRoutes: [NSRegularExpression]
    private let blockedRoutes: [NSRegularExpression]
    private let blockedSchemes: Set<String>
    private let blockedHosts: [String]

    // Instagram's login pages: the login form, Meta's account check and its captcha
    // (/auth_platform/recaptcha/), and the challenges. None of our code runs on them (owner, 2026-11-14):
    // our scroll probe's patched browser functions made Instagram's reCAPTCHA fail there, and the login
    // looped. The filter script and the app's own scripts stop at their first line, and the content rules
    // end with an ignore-previous-rules rule for each (filters.json; keep the two lists the same).
    static let authPaths = ["accounts", "auth_platform", "challenge"]

    // The same as a JavaScript regular expression on location.pathname.
    static let authPathPattern = "^/(" + authPaths.joined(separator: "|") + ")/"

    static func isAuthPath(_ path: String) -> Bool {
        authPaths.contains { path.hasPrefix("/\($0)/") }
    }

    private init(ruleList: WKContentRuleList?, userScript: WKUserScript, ruleIDs: [String], routes: FilterFile.Routes, blockedRoutes: [String]) {
        self.ruleList = ruleList
        self.userScript = userScript
        self.ruleIDs = ruleIDs
        allowedRoutes = routes.allow.map { try! NSRegularExpression(pattern: $0) }
        self.blockedRoutes = blockedRoutes.map { try! NSRegularExpression(pattern: $0) }
        blockedSchemes = Set(routes.blockedSchemes)
        blockedHosts = routes.blockedHosts
    }

    // Bundled files are part of the app; a missing or invalid one is a packaging bug. The rules
    // marked with a PIN toggle that's on are left out (a change of the toggles loads them again).
    static func load(togglesOn: Set<PINToggle> = PINToggle.onByDefault) async -> FilterEngine {
        guard
            let jsonURL = Bundle.main.url(forResource: "filters", withExtension: "json"),
            let data = try? Data(contentsOf: jsonURL),
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let contentRules = object["contentRules"] as? [[String: Any]],
            let contentRulesData = try? JSONSerialization.data(withJSONObject: contentRules),
            let file = try? JSONDecoder().decode(FilterFile.self, from: data),
            let scriptURL = Bundle.main.url(forResource: "FilterScript", withExtension: "js"),
            let script = try? String(contentsOf: scriptURL, encoding: .utf8)
        else {
            fatalError("Bundled filters.json or FilterScript.js is missing or invalid")
        }

        // Content rule selectors are only passed to the script for the debug counts.
        let contentRuleSelectors = contentRules.enumerated().compactMap { index, rule -> ScriptConfig.Rule? in
            guard let action = rule["action"] as? [String: Any], let selector = action["selector"] as? String else { return nil }
            return ScriptConfig.Rule(id: "contentRules.\(index)", selector: selector)
        }
        let disabled = DebugSwitches.disabledRules
        let allOff = DebugSwitches.allFiltersOff
        let lifted = Set(togglesOn.map(\.rawValue))
        let applies = { (id: String, pinToggle: String?) in
            !disabled.contains(id) && !(pinToggle.map(lifted.contains) ?? false)
        }
        let config = ScriptConfig(
            css: allOff ? [] : file.css.filter { applies($0.id, $0.pinToggle) },
            observer: allOff ? [] : file.observer.filter { applies($0.id, $0.pinToggle) },
            contentRuleSelectors: contentRuleSelectors,
            measure: DebugSwitches.measurePerformance,
            yourStoryLabel: String(localized: "Your story", comment: "Story tray: our own first circle to add or view your story."),
            authPathPattern: authPathPattern
        )
        let configJSON = String(decoding: try! JSONEncoder().encode(config), as: UTF8.self)
        let userScript = WKUserScript(
            source: "(function (config) {\n\(script)\n})(\(configJSON));",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: .defaultClient
        )

        let ruleList = DebugSwitches.contentRulesOff || allOff ? nil : await compileRuleList(String(decoding: contentRulesData, as: UTF8.self))
        let ruleIDs = file.css.map(\.id) + file.observer.map(\.id)
        let blockedRoutes = file.routes.block + file.routes.pinToggleBlock.filter { !lifted.contains($0.key) }.flatMap(\.value)
        return FilterEngine(ruleList: ruleList, userScript: userScript, ruleIDs: ruleIDs, routes: file.routes, blockedRoutes: blockedRoutes)
    }

    // Compiled once and cached by WebKit; the identifier changes whenever the rules do.
    private static func compileRuleList(_ encodedRules: String) async -> WKContentRuleList? {
        let hash = SHA256.hash(data: Data(encodedRules.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        let identifier = "filters-\(hash)"
        let store = WKContentRuleListStore.default()!

        if let cached = try? await store.contentRuleList(forIdentifier: identifier) {
            return cached
        }

        store.getAvailableContentRuleListIdentifiers { identifiers in
            for old in identifiers ?? [] where old != identifier {
                store.removeContentRuleList(forIdentifier: old) { _ in }
            }
        }

        do {
            return try await store.compileContentRuleList(forIdentifier: identifier, encodedContentRuleList: encodedRules)
        } catch {
            // The CSS and route layers still work without the content rules.
            print("Content rule compilation failed: \(error)")
            return nil
        }
    }

    func blocksRoute(_ path: String) -> Bool {
        let range = NSRange(path.startIndex..., in: path)
        if allowedRoutes.contains(where: { $0.firstMatch(in: path, range: range) != nil }) {
            return false
        }
        return blockedRoutes.contains { $0.firstMatch(in: path, range: range) != nil }
    }

    // instagram:// would open the real Instagram app (a redirect loop with the Shortcuts automation).
    // Every Instagram app scheme counts (instagram://, instagram-stories://, …), not only the listed ones.
    func blocksAppLink(_ url: URL) -> Bool {
        if let scheme = url.scheme?.lowercased(), blockedSchemes.contains(scheme) || scheme.hasPrefix("instagram") {
            return true
        }
        guard let host = url.host?.lowercased() else { return false }
        return blockedHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
    }
}
