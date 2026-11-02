import Combine
import FamilyControls
import Foundation
import ManagedSettings
import Observation
import UIKit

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
        // Screen Time access turned off (in Settings) or refused. Turned off in Settings, it comes back
        // as "not determined" (build 60), so that counts as off once access was approved.
        case off
    }

    static let shared = Protection()

    private static let defaults = UserDefaults(suiteName: "group.com.adi.unreel")
    private static let selectionKey = "protectionSelection"
    private static let wasApprovedKey = "protectionWasApproved"
    private static let filtersWhileAwayKey = "filterWhileAwayExperiment"
    // Debug tool (until Phase 7): its own store, so the experiment never mixes with the real settings.
    private static let experimentStore = ManagedSettingsStore(named: .init("browserHoleExperiment"))
    // Experiment (c), debug tool until Phase 7: its own store too, so (b) stays as it is.
    private static let awayStore = ManagedSettingsStore(named: .init("filterWhileAwayExperiment"))
    // instagram.com redirects to www, so the filter test blocks both.
    private static let instagramDomains: Set<WebDomain> = [WebDomain(domain: "instagram.com"), WebDomain(domain: "www.instagram.com")]

    private(set) var authorization: AuthorizationStatus
    private(set) var isRequestingAuthorization = false
    // Screen Time access was approved at least once (kept in the App Group).
    private(set) var wasApproved: Bool
    private(set) var selection: FamilyActivitySelection
    // The browser-hole experiment: (a) Screen Time's shield on the selected instagram.com token,
    // (b) the web content filter on instagram.com.
    private(set) var shieldsWebDomains: Bool
    private(set) var filtersWebContent: Bool
    // (c) the web content filter on instagram.com only while Unreel isn't in the foreground (build 60:
    // (b) blocks Unreel's own web view too).
    private(set) var filtersWhileAway: Bool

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
        default: wasApproved ? .off : .notSetUp
        }
    }

    private init() {
        authorization = AuthorizationCenter.shared.authorizationStatus
        wasApproved = Self.defaults?.bool(forKey: Self.wasApprovedKey) == true
        selection = Self.defaults?.data(forKey: Self.selectionKey)
            .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
        shieldsWebDomains = Self.experimentStore.shield.webDomains != nil
        filtersWebContent = Self.experimentStore.webContent.blockedByFilter != nil
        filtersWhileAway = Self.defaults?.bool(forKey: Self.filtersWhileAwayKey) == true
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

    // One request at a time: more taps while iOS asks gave "authorizationConflict" (build 60).
    func requestAuthorization() async {
        guard !isRequestingAuthorization else { return }
        isRequestingAuthorization = true
        defer { isRequestingAuthorization = false }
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

    func setFiltersWhileAway(_ on: Bool) {
        filtersWhileAway = on
        Self.defaults?.set(on, forKey: Self.filtersWhileAwayKey)
        HomeLog.write("browser hole (c) filter while away: " + (on ? "enabled" : "disabled"))
    }

    // (c) is in effect: Unreel is in the foreground and has turned the filter off.
    var isAwayFilterOff: Bool {
        filtersWhileAway && Self.awayStore.webContent.blockedByFilter == nil
    }

    // When Unreel goes to the background (or is quit), in a background task so it's applied before
    // iOS suspends the app.
    func turnOnAwayFilter(_ reason: String) {
        guard filtersWhileAway, Self.awayStore.webContent.blockedByFilter == nil else { return }
        let task = UIApplication.shared.beginBackgroundTask(withName: "filter (c) on", expirationHandler: nil)
        let start = ContinuousClock.now
        Self.awayStore.webContent.blockedByFilter = .specific(Self.instagramDomains)
        HomeLog.write("filter (c) on (\(reason), \(Self.milliseconds(since: start)) ms)")
        if task != .invalid {
            UIApplication.shared.endBackgroundTask(task)
        }
    }

    // At launch and when Unreel comes back, before any page loads or resumes. Also when (c) was
    // disabled meanwhile. True if it was on, so the tabs it blocked can load again.
    func turnOffAwayFilter(_ reason: String) -> Bool {
        guard Self.awayStore.webContent.blockedByFilter != nil else { return false }
        let start = ContinuousClock.now
        Self.awayStore.webContent.blockedByFilter = nil
        HomeLog.write("filter (c) off (\(reason), \(Self.milliseconds(since: start)) ms)")
        return true
    }

    private static func milliseconds(since start: ContinuousClock.Instant) -> Int {
        Int((ContinuousClock.now - start) / .milliseconds(1))
    }

    private func update(_ newAuthorization: AuthorizationStatus) {
        authorization = newAuthorization
        if newAuthorization == .approved, !wasApproved {
            wasApproved = true
            Self.defaults?.set(true, forKey: Self.wasApprovedKey)
        }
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
