import Combine
import FamilyControls
import Foundation
import ManagedSettings
import Observation

// Phase 4a: Screen Time (FamilyControls, `.individual`) is only the penalty for using the real
// Instagram. This part: the authorization, the selection of the Instagram app and instagram.com
// (persisted in the App Group), and the browser-hole experiment: does blocking instagram.com for
// Safari also block Unreel's own WKWebView?
@MainActor
@Observable
final class Protection {
    // Raw values for the URL log.
    enum Status: String {
        case notSetUp = "not set up"
        case on
        // Screen Time access turned off (in Settings) or refused.
        case off
    }

    static let shared = Protection()

    private static let defaults = UserDefaults(suiteName: "group.com.adi.unreel")
    private static let selectionKey = "protectionSelection"
    // Debug tool (until Phase 7): its own store, so the experiment never mixes with the real settings.
    private static let experimentStore = ManagedSettingsStore(named: .init("browserHoleExperiment"))
    // instagram.com redirects to www, so the filter test blocks both.
    private static let instagramDomains: Set<WebDomain> = [WebDomain(domain: "instagram.com"), WebDomain(domain: "www.instagram.com")]

    private(set) var authorization: AuthorizationStatus
    private(set) var selection: FamilyActivitySelection
    // The browser-hole experiment: (a) Screen Time's shield on the selected instagram.com token,
    // (b) the web content filter on instagram.com.
    private(set) var shieldsWebDomains: Bool
    private(set) var filtersWebContent: Bool

    @ObservationIgnored private var authorizationUpdates: AnyCancellable?
    @ObservationIgnored private var loggedState: String?

    // Tokens are opaque: only their counts can be checked.
    var hasOneApp: Bool { selection.applicationTokens.count == 1 }
    var hasCategories: Bool { !selection.categoryTokens.isEmpty }
    var hasWebsite: Bool { !selection.webDomainTokens.isEmpty }

    var status: Status {
        switch authorization {
        case .approved: hasOneApp && !hasCategories && hasWebsite ? .on : .notSetUp
        case .denied: .off
        default: .notSetUp
        }
    }

    private init() {
        authorization = AuthorizationCenter.shared.authorizationStatus
        selection = Self.defaults?.data(forKey: Self.selectionKey)
            .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
        shieldsWebDomains = Self.experimentStore.shield.webDomains != nil
        filtersWebContent = Self.experimentStore.webContent.blockedByFilter != nil
        // Besides the check on every foreground: the status can arrive late after launch.
        authorizationUpdates = AuthorizationCenter.shared.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                MainActor.assumeIsolated {
                    self?.update(status)
                }
            }
    }

    // On every foreground: Screen Time access can be turned off in Settings meanwhile.
    func refresh() {
        update(AuthorizationCenter.shared.authorizationStatus)
    }

    func requestAuthorization() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch {
            HomeLog.write("protection: Screen Time request failed: \(error)")
        }
        refresh()
    }

    func save(_ newSelection: FamilyActivitySelection) {
        selection = newSelection
        Self.defaults?.set(try? JSONEncoder().encode(newSelection), forKey: Self.selectionKey)
        HomeLog.write("protection: selected \(newSelection.applicationTokens.count) app(s), \(newSelection.categoryTokens.count) "
            + "categories, \(newSelection.webDomainTokens.count) website(s)")
        logState()
    }

    // Debug tool (until Phase 7): the browser-hole experiment, each reversible.
    func setShieldsWebDomains(_ on: Bool) {
        Self.experimentStore.shield.webDomains = on ? selection.webDomainTokens : nil
        shieldsWebDomains = on
        HomeLog.write("browser hole (a) shield.webDomains: " + (on ? "on (\(selection.webDomainTokens.count) website token(s))" : "off"))
    }

    func setFiltersWebContent(_ on: Bool) {
        Self.experimentStore.webContent.blockedByFilter = on ? .specific(Self.instagramDomains) : nil
        filtersWebContent = on
        HomeLog.write("browser hole (b) webContent.blockedByFilter: " + (on ? "on (instagram.com, www.instagram.com)" : "off"))
    }

    private func update(_ newAuthorization: AuthorizationStatus) {
        authorization = newAuthorization
        logState()
    }

    // Every change of the authorization or the status, once.
    private func logState() {
        let authorizationName = switch authorization {
        case .approved: "approved"
        case .denied: "denied"
        case .notDetermined: "not determined"
        @unknown default: "unknown"
        }
        let state = "protection: Screen Time \(authorizationName), \(status.rawValue)"
        guard state != loggedState else { return }
        loggedState = state
        HomeLog.write(state)
    }
}
