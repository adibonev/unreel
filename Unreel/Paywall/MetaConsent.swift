import Foundation
import Observation
import StoreKit

// 1.0.1 (owner, 2026-11-20): where the App Store storefront is in the EU/EEA, the UK or Switzerland, the
// Facebook SDK isn't even started until the user allows it: one question after onboarding, before the
// paywall ("Allow" / "No thanks"), and a switch in the Unreel tab to change it. Elsewhere Meta app events
// are on as before. The answer stays on this iPhone, in the app's own defaults: a reinstall asks again.
@MainActor
@Observable
final class MetaConsent {
    static let shared = MetaConsent()

    private static let choiceKey = "metaConsent"
    private static let storefrontKey = "metaStorefront"

    // ISO 3166-1 alpha-3, as StoreKit's Storefront.countryCode gives it: the EU's 27, the rest of the EEA
    // (Iceland, Liechtenstein, Norway), the UK and Switzerland.
    static let region: Set<String> = [
        "AUT", "BEL", "BGR", "HRV", "CYP", "CZE", "DNK", "EST", "FIN", "FRA", "DEU", "GRC", "HUN", "IRL",
        "ITA", "LVA", "LTU", "LUX", "MLT", "NLD", "POL", "PRT", "ROU", "SVK", "SVN", "ESP", "SWE",
        "ISL", "LIE", "NOR",
        "GBR", "CHE",
    ]

    // "Allow" is true, "No thanks" false; nil until the user answers.
    private(set) var choice = UserDefaults.standard.object(forKey: MetaConsent.choiceKey) as? Bool
    // The storefront's country, the last one StoreKit gave; nil until it gives one (offline at first launch).
    private(set) var storefront = UserDefaults.standard.string(forKey: MetaConsent.storefrontKey)

    private init() {}

    // In the region, or not known yet: then we ask rather than guess.
    var needsConsent: Bool {
        storefront.map(Self.region.contains) ?? true
    }

    // The user's own answer wins wherever the storefront is now; without one, only outside the region.
    var allowsMeasurement: Bool {
        choice ?? !needsConsent
    }

    // Onboarding's question (Onboarding.next).
    var shouldAsk: Bool {
        choice == nil && needsConsent
    }

    // The Unreel tab's switch: in the region, or for anyone who answered the question.
    var showsSetting: Bool {
        choice != nil || storefront.map(Self.region.contains) == true
    }

    func set(_ allowed: Bool, from source: String) {
        choice = allowed
        UserDefaults.standard.set(allowed, forKey: Self.choiceKey)
        HomeLog.write("meta consent: \(allowed ? "allowed" : "declined") (\(source))")
        MetaEvents.startIfAllowed("consent")
    }

    // Debug tool's Reset onboarding: the question comes again, and until it's answered no event is sent
    // (an SDK already started stays started for this run, with every event held back by MetaEvents).
    func reset() {
        choice = nil
        UserDefaults.standard.removeObject(forKey: Self.choiceKey)
    }

    // At launch, then on every storefront change (the user switched App Store country).
    func watchStorefront() {
        Task {
            if let current = await Storefront.current {
                update(current.countryCode)
            }
            for await storefront in Storefront.updates {
                update(storefront.countryCode)
            }
        }
    }

    private func update(_ countryCode: String) {
        guard countryCode != storefront else { return }
        storefront = countryCode
        UserDefaults.standard.set(countryCode, forKey: Self.storefrontKey)
        HomeLog.write("meta consent: storefront \(countryCode)" + (Self.region.contains(countryCode) ? ", asks first" : ""))
        MetaEvents.startIfAllowed("storefront")
    }
}
