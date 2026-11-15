import Combine
import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings
import Observation
import UIKit
import UserNotifications

// Phase 4: Screen Time (FamilyControls, `.individual`) is only the penalty for using the real
// Instagram. The authorization, the selection of the Instagram app (persisted in the App Group; a
// website picked with it is kept but unused), the web filter on instagram.com while Unreel isn't in the foreground (the browser
// hole), and the monitor that shields the real Instagram (see Penalty).
@MainActor
@Observable
final class Protection {
    // Raw values for the URL log.
    enum Status: String {
        // Until Screen Time's answer settles: at launch it reports "not determined" for a moment
        // before the real status (build 62: 6 ms), and nothing may react to that.
        case checking
        case notSetUp = "not set up"
        case on
        // Screen Time access turned off (in Settings) or refused. Turned off in Settings, it comes back
        // as "not determined" (build 60), so that counts as off once access was approved.
        case off
        // "Stop protection" (5b): with the PIN, or after 48 hours. Unreel still hides Reels.
        case stopped
        // No trial, subscription or lifetime (6c): Unreel shows only the paywall and never locks the real
        // Instagram. Back on with an entitlement.
        case noEntitlement = "no entitlement"
    }

    static let shared = Protection()

    private static let defaults = Penalty.defaults
    private static let wasApprovedKey = "protectionWasApproved"
    private static let stoppedKey = "protectionStopped"
    private static let protectedSinceKey = "protectedSince"
    private static let withoutAppKey = "setUpWithoutApp"
    private static let monitorLogReadKey = "monitorLogReadUpTo"
    // The browser hole (builds 60–62): Screen Time's web content filter blocks instagram.com in Safari
    // and Chrome but also in Unreel's own web view, so it's on only while Unreel isn't in the foreground.
    private static let awayStore = ManagedSettingsStore(named: .init("awayFilter"))
    // instagram.com redirects to www, so the filter blocks both.
    private static let instagramDomains: Set<WebDomain> = [WebDomain(domain: "instagram.com"), WebDomain(domain: "www.instagram.com")]
    // Debug tool (until Phase 7): builds 60–62's experiment stores, cleared in case one was left on.
    private static let experimentStoreNames = ["browserHoleExperiment", "filterWhileAwayExperiment"]
    private static let settleDelay: TimeInterval = 2

    private(set) var authorization: AuthorizationStatus
    // Screen Time gave a definite answer, or 2 s have passed since launch.
    private(set) var isSettled: Bool
    private(set) var isRequestingAuthorization = false
    // Screen Time access was approved at least once (kept in the App Group).
    private(set) var wasApproved: Bool
    private(set) var selection: FamilyActivitySelection
    // Set up without the Instagram app (owner, 2026-11-15): it isn't installed, so there's no app to pick,
    // redirect or shield, and protection is the web filter on instagram.com alone. Kept in the App Group
    // until an app is picked (the Unreel tab offers it once Instagram is installed).
    private(set) var isWithoutApp: Bool
    // The real Instagram is shielded: Unreel shows a banner until the automation is back.
    private(set) var isShielded = Penalty.isShielded
    private(set) var isStopped: Bool
    // The streak "days protected" counts the calendar days since then, that day included (App Group: a
    // reinstall resets it).
    private(set) var protectedSince: Date?
    // The Screen Time lock works: the monitor runs and its extension started an interval (at the
    // start or at midnight) within the last 26 hours. Build 87: "monitor: started", but iOS never ran
    // the extension, and no event since 2 Nov although protection was on.
    private(set) var isMonitorWorking = true
    // Up to 15 s after a start, until the extension logs its interval.
    private(set) var isCheckingMonitor = false

    @ObservationIgnored private var authorizationUpdates: AnyCancellable?
    @ObservationIgnored private var loggedState: String?
    @ObservationIgnored private var loggedMonitorState: String?
    // Set on every foreground: the streak's line is logged once the status is known.
    @ObservationIgnored private var isStreakLogDue = false
    // The web filter was on when Unreel launched and hasn't reached the foreground since.
    @ObservationIgnored private var wasAwayFilterOnAtLaunch = false

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift). Debug builds only: TestFlight archives
    // Release, so testers never get it. The simulator has no Screen Time, so the Unreel tab's protection
    // states are set here: while set, `status` is the given one, Screen Time reads approved with
    // Instagram selected, and the Screen Time lock reads working (no monitor runs on the simulator).
    // Nothing is saved; the monitor, the shield and the web filter aren't touched.
    @ObservationIgnored private var snapshotStatus: Status?
    @ObservationIgnored private var beforeSnapshot: (authorization: AuthorizationStatus, protectedSince: Date?,
                                                     isMonitorWorking: Bool, isCheckingMonitor: Bool)?
    @ObservationIgnored private var withoutAppBeforeSnapshot: Bool?

    // Screenshot tests only: the Unreel tab set up without the Instagram app (nil puts the real flag back).
    // Not saved.
    func setWithoutAppForSnapshots(_ withoutApp: Bool?) {
        if let withoutApp {
            if withoutAppBeforeSnapshot == nil {
                withoutAppBeforeSnapshot = isWithoutApp
            }
            isWithoutApp = withoutApp
        } else if let before = withoutAppBeforeSnapshot {
            isWithoutApp = before
            withoutAppBeforeSnapshot = nil
        }
    }

    // Nil puts the real state back.
    func setSnapshotState(status: Status?, protectedSince: Date?) {
        if let status {
            if beforeSnapshot == nil {
                beforeSnapshot = (authorization, self.protectedSince, isMonitorWorking, isCheckingMonitor)
            }
            snapshotStatus = status
            authorization = .approved
            self.protectedSince = protectedSince
            isMonitorWorking = true
            isCheckingMonitor = false
        } else if let beforeSnapshot {
            snapshotStatus = nil
            authorization = beforeSnapshot.authorization
            self.protectedSince = beforeSnapshot.protectedSince
            isMonitorWorking = beforeSnapshot.isMonitorWorking
            isCheckingMonitor = beforeSnapshot.isCheckingMonitor
            self.beforeSnapshot = nil
        }
    }
    #endif

    // Tokens are opaque: only their counts can be checked.
    var hasOneApp: Bool { selection.applicationTokens.count == 1 }
    var hasCategories: Bool { !selection.categoryTokens.isEmpty }

    // Screen Time access and the Instagram selection are done (onboarding's step; the paywall comes later).
    var isSetUp: Bool {
        #if DEBUG
        if snapshotStatus != nil {
            return true
        }
        #endif
        return Self.isSetUp(isApproved: authorization == .approved, apps: selection.applicationTokens.count,
                            categories: selection.categoryTokens.count, websites: selection.webDomainTokens.count,
                            withoutApp: isWithoutApp)
    }

    // Exactly one app (Instagram) and no categories. A website is accepted, never required (owner, build
    // 90): the picker lists only websites in Screen Time's history, so after App & Website Activity was
    // turned off and on, or for anyone who never opened instagram.com in Safari, there's none to pick;
    // and the token isn't used: the web filter (c) blocks instagram.com by name (instagramDomains), the
    // monitor and the shield use only the app. Without the Instagram app installed (withoutApp), no app at
    // all is right.
    nonisolated static func isSetUp(isApproved: Bool, apps: Int, categories: Int, websites: Int, withoutApp: Bool = false) -> Bool {
        isApproved && categories == 0 && (apps == 1 || withoutApp && apps == 0)
    }

    var status: Status {
        #if DEBUG
        if let snapshotStatus {
            return snapshotStatus
        }
        #endif
        if isStopped {
            return .stopped
        }
        switch Purchases.shared.isEntitled {
        case nil: return .checking
        case false?: return .noEntitlement
        case true?: break
        }
        return switch authorization {
        case .approved: isSetUp ? .on : .notSetUp
        case .denied: .off
        default: isSettled ? (wasApproved ? .off : .notSetUp) : .checking
        }
    }

    private init() {
        for name in Self.experimentStoreNames {
            ManagedSettingsStore(named: .init(name)).clearAllSettings()
        }
        let authorization = AuthorizationCenter.shared.authorizationStatus
        self.authorization = authorization
        isSettled = authorization != .notDetermined
        wasApproved = Self.defaults?.bool(forKey: Self.wasApprovedKey) == true
        isStopped = Self.defaults?.bool(forKey: Self.stoppedKey) == true
        protectedSince = Self.defaults?.object(forKey: Self.protectedSinceKey) as? Date
        selection = Penalty.selection ?? FamilyActivitySelection()
        isWithoutApp = Self.defaults?.bool(forKey: Self.withoutAppKey) == true
        // Besides the check on every foreground: the status can arrive late after launch.
        authorizationUpdates = AuthorizationCenter.shared.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                MainActor.assumeIsolated {
                    self?.update(status)
                }
            }
        Self.logActivities()
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settleDelay) { [weak self] in
            MainActor.assumeIsolated {
                self?.settle()
            }
        }
    }

    // On every foreground: Screen Time access can be turned off in Settings meanwhile, and the
    // monitor may have run.
    func refresh() {
        isStreakLogDue = true
        wasAwayFilterOnAtLaunch = false
        update(AuthorizationCenter.shared.authorizationStatus)
    }

    // One request at a time: more taps while iOS asks gave "authorizationConflict" (build 60).
    func requestAuthorization() async {
        guard !isRequestingAuthorization else { return }
        isRequestingAuthorization = true
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch {
            HomeLog.write("protection: Screen Time request failed: \(error)")
        }
        isRequestingAuthorization = false
        update(AuthorizationCenter.shared.authorizationStatus)
    }

    func save(_ newSelection: FamilyActivitySelection) {
        selection = newSelection
        Self.defaults?.set(try? JSONEncoder().encode(newSelection), forKey: Penalty.selectionKey)
        // The monitor starts again with the new app.
        Self.defaults?.removeObject(forKey: Penalty.setupKey)
        HomeLog.write("protection: selected \(newSelection.applicationTokens.count) app(s), \(newSelection.categoryTokens.count) "
            + "categories, \(newSelection.webDomainTokens.count) website(s)")
        if isWithoutApp, newSelection.applicationTokens.count == 1 {
            isWithoutApp = false
            Self.defaults?.removeObject(forKey: Self.withoutAppKey)
            HomeLog.write("protection: the Instagram app is picked now (no longer set up without it)")
        }
        statusMayHaveChanged()
    }

    // Onboarding's Screen Time step when Instagram isn't installed: access alone sets protection up.
    func setUpWithoutApp() {
        guard !isWithoutApp else { return }
        isWithoutApp = true
        Self.defaults?.set(true, forKey: Self.withoutAppKey)
        HomeLog.write("protection: set up without the Instagram app (web filter only)")
        statusMayHaveChanged()
    }

    // Protection is on and Unreel (in the foreground) has turned the web filter off.
    var isAwayFilterOff: Bool {
        status == .on && Self.awayStore.webContent.blockedByFilter == nil
    }

    // When Unreel goes to the background (or is quit), in a background task so it's applied before
    // iOS suspends the app.
    func turnOnAwayFilter(_ reason: String) {
        guard status == .on, Self.awayStore.webContent.blockedByFilter == nil else { return }
        let task = UIApplication.shared.beginBackgroundTask(withName: "filter (c) on", expirationHandler: nil)
        let start = ContinuousClock.now
        Self.awayStore.webContent.blockedByFilter = .specific(Self.instagramDomains)
        HomeLog.write("filter (c) on (\(reason), \(Self.milliseconds(since: start)) ms)")
        if task != .invalid {
            UIApplication.shared.endBackgroundTask(task)
        }
    }

    // Before the first page, whether or not Unreel comes to the foreground.
    func turnOffAwayFilterAtLaunch() {
        wasAwayFilterOnAtLaunch = turnOffAwayFilter("launch")
    }

    // iOS 26+: the Open Unreel action launched Unreel in the background and left it there (a post
    // window, or iOS didn't let it come forward). The launch turned the web filter off and no trip to
    // the background follows to turn it on, so Safari would open instagram.com until then. Status
    // "checking" counts: a launch in the background may not have Screen Time's answer yet.
    func actionStayedInBackground() {
        guard wasAwayFilterOnAtLaunch, status == .on || status == .checking,
              UIApplication.shared.applicationState == .background,
              Self.awayStore.webContent.blockedByFilter == nil else { return }
        wasAwayFilterOnAtLaunch = false
        Self.awayStore.webContent.blockedByFilter = .specific(Self.instagramDomains)
        Penalty.log("filter (c) on (Unreel launched in the background by the Open Unreel action)")
    }

    // At launch and when Unreel comes back, before any page loads or resumes; also when protection
    // was turned off meanwhile. True if it was on, so the tabs it blocked can load again.
    func turnOffAwayFilter(_ reason: String) -> Bool {
        guard Self.awayStore.webContent.blockedByFilter != nil else { return false }
        let start = ContinuousClock.now
        Self.awayStore.webContent.blockedByFilter = nil
        HomeLog.write("filter (c) off (\(reason), \(Self.milliseconds(since: start)) ms)")
        return true
    }

    // The automation ran "Open Unreel" (the OpenUnreelIntent): it's back, so the shield goes. Logged
    // either way, which also shows whether the automation still fires on a shielded Instagram.
    func automationDidRun() {
        if Penalty.isShielded {
            Penalty.lift()
            HomeLog.write("redirect: ran while shielded → shield lifted")
        } else {
            HomeLog.write("redirect: ran, not shielded")
        }
        updateShieldState()
    }

    // Days protected so far, the day protection turned on included.
    var streakDays: Int {
        Streak.days(since: protectedSince, now: .now, calendar: .current)
    }

    // Debug tool (until Phase 7; D5): the streak as if protection turned on `days - 1` days ago, so today is
    // day `days`. A new start, so the milestones start over too.
    func setStreakDaysForDebug(_ days: Int) {
        protectedSince = Calendar.current.date(byAdding: .day, value: -(days - 1), to: .now)
        Self.defaults?.set(protectedSince, forKey: Self.protectedSinceKey)
        HomeLog.write("streak: set to day \(days) (debug)")
    }

    // "Stop protection" ends (with the PIN, or after 48 hours): the monitor stops, the shield and the
    // web filter go, the streak resets (see statusMayHaveChanged). The screens then tell how to remove
    // the automation; Unreel itself keeps hiding Reels.
    func stop() {
        isStopped = true
        Self.defaults?.set(true, forKey: Self.stoppedKey)
        Penalty.lift()
        _ = turnOffAwayFilter("protection stopped")
        HomeLog.write("protection: stopped")
        statusMayHaveChanged()
    }

    // 6c: an entitlement started or ended. Without one the monitor stops (updateMonitoring), and the shield
    // and the web filter go; with one again, protection is back as it was (on, unless the user stopped it).
    func entitlementDidChange() {
        if status == .noEntitlement {
            if Penalty.isShielded {
                Penalty.lift()
                HomeLog.write("protection: no entitlement → shield lifted")
            }
            _ = turnOffAwayFilter("no entitlement")
        }
        statusMayHaveChanged()
    }

    // Stricter: free.
    func resume() {
        isStopped = false
        Self.defaults?.removeObject(forKey: Self.stoppedKey)
        HomeLog.write("protection: turned back on")
        statusMayHaveChanged()
    }

    // The Unreel tab's "Check again": the monitor starts over (its count restarts too).
    func restartMonitoring() {
        guard status == .on, !selection.applicationTokens.isEmpty else { return }
        let center = DeviceActivityCenter()
        center.stopMonitoring([Penalty.activity])
        HomeLog.write("monitor: restarting (Check again)")
        startMonitoring(center)
    }

    // Debug tool (until Phase 7).
    func shieldNow() {
        HomeLog.write("shield now (debug): \(Penalty.shield()) app(s)")
        updateShieldState()
    }

    // Debug tool (until Phase 7).
    func liftShield() {
        Penalty.lift()
        HomeLog.write("shield lifted (debug)")
        updateShieldState()
    }

    private static func milliseconds(since start: ContinuousClock.Instant) -> Int {
        Int((ContinuousClock.now - start) / .milliseconds(1))
    }

    private func settle() {
        guard !isSettled else { return }
        isSettled = true
        statusMayHaveChanged()
    }

    private func update(_ newAuthorization: AuthorizationStatus) {
        authorization = newAuthorization
        if newAuthorization != .notDetermined {
            isSettled = true
        }
        if newAuthorization == .approved, !wasApproved {
            wasApproved = true
            Self.defaults?.set(true, forKey: Self.wasApprovedKey)
        }
        statusMayHaveChanged()
    }

    private func statusMayHaveChanged() {
        logState()
        updateMonitoring()
        updateShieldState()
        updateStreak()
    }

    // The streak runs while protection is on and resets only when protection definitely ended (owner,
    // 2026-11-09). Build 87 reset it at launch: Screen Time still said "not determined" after the 2 s
    // settle (17:48:23, "off" since access was approved once), then "approved" 3.5 minutes later.
    private func updateStreak() {
        guard status != .checking else { return }
        if status == .on, protectedSince == nil {
            protectedSince = .now
            Self.defaults?.set(protectedSince, forKey: Self.protectedSinceKey)
            HomeLog.write("streak: counting from now")
        } else if status != .on, protectedSince != nil, let reason = streakResetReason {
            HomeLog.write("streak: reset after \(streakDays) day(s): \(reason)")
            protectedSince = nil
            Self.defaults?.removeObject(forKey: Self.protectedSinceKey)
        }
        if isStreakLogDue {
            isStreakLogDue = false
            HomeLog.write(streakLine)
        }
    }

    // Nil while the state can still change by itself: Screen Time "not determined" (at launch for
    // minutes, build 87; revoking access in Settings reads the same, build 67), or an entitlement known
    // only from the App Group's cache.
    private var streakResetReason: String? {
        switch status {
        case .stopped:
            "protection stopped"
        case .off:
            authorization == .denied ? "Screen Time access denied" : nil
        case .notSetUp:
            authorization == .approved ? "Instagram is no longer the one selected app (\(selection.applicationTokens.count) app(s), "
                + "\(selection.categoryTokens.count) categories)" : nil
        case .noEntitlement:
            Purchases.shared.hasStoreKitAnswer ? "no entitlement, StoreKit's answer (expected in TestFlight once a sandbox subscription runs out)" : nil
        case .on, .checking:
            nil
        }
    }

    private var streakLine: String {
        guard let protectedSince else { return "streak: not counting (protection \(status.rawValue))" }
        let since = protectedSince.formatted(.dateTime.year().month().day().hour().minute().second())
        return status == .on
            ? "streak: \(streakDays) day(s) since \(since)"
            : "streak: not counting (protection \(status.rawValue)), \(streakDays) day(s) kept since \(since)"
    }

    // On every foreground too: the monitor may have shielded Instagram meanwhile.
    private func updateShieldState() {
        let shielded = Penalty.isShielded
        if shielded != isShielded {
            isShielded = shielded
        }
        logMonitorState()
    }

    // The monitor runs while protection is on. Checked on every launch and foreground and when the
    // status or the selection changes; starting it again would restart its count, so it starts only
    // when it isn't running with the current setup. Not while iOS asks for Screen Time access: the
    // approval arrives during the request, and build 67 started at that moment and again when the
    // request returned (the activity wasn't listed then), so it starts once the request is done.
    private func updateMonitoring() {
        let center = DeviceActivityCenter()
        let isRunning = center.activities.contains(Penalty.activity)
        switch status {
        case .checking:
            return
        case .on where selection.applicationTokens.isEmpty:
            // Set up without the Instagram app: nothing to watch or shield (the web filter still works).
            guard isRunning else { return }
            center.stopMonitoring([Penalty.activity])
            Self.defaults?.removeObject(forKey: Penalty.setupKey)
            HomeLog.write("monitor: stopped (no app selected)")
        case .on:
            guard !isRequestingAuthorization,
                  !isRunning || Self.defaults?.string(forKey: Penalty.setupKey) != Penalty.setup else { return }
            startMonitoring(center)
        case .notSetUp, .off, .stopped, .noEntitlement:
            guard isRunning else { return }
            center.stopMonitoring([Penalty.activity])
            Self.defaults?.removeObject(forKey: Penalty.setupKey)
            HomeLog.write("monitor: stopped (protection \(status.rawValue))")
        }
    }

    private func startMonitoring(_ center: DeviceActivityCenter) {
        let events = Dictionary(uniqueKeysWithValues: (1...Penalty.markCount).map { minute in
            (Penalty.eventName(minute: minute), Self.event(applications: selection.applicationTokens, minutes: minute))
        })
        Penalty.countDidStart()
        let startedAt = Date()
        do {
            try center.startMonitoring(Penalty.activity, during: Penalty.schedule, events: events)
            Self.defaults?.set(Penalty.setup, forKey: Penalty.setupKey)
            HomeLog.write("monitor: started (\(Penalty.setup))")
            logRegistered(events, center: center)
            watchExtensionStart(since: startedAt)
        } catch {
            HomeLog.write("monitor: start failed: \(error)")
        }
        requestNotifications()
    }

    // The extension logs "interval started" within milliseconds of a start (build 64: 1 ms); checked
    // every second for 15 s.
    private func watchExtensionStart(since startedAt: Date) {
        isCheckingMonitor = true
        Task {
            for _ in 0..<15 {
                if let started = Penalty.intervalStartedAt, started >= startedAt {
                    break
                }
                try? await Task.sleep(for: .seconds(1))
            }
            if let started = Penalty.intervalStartedAt, started >= startedAt {
                HomeLog.write("monitor: extension started \(Int(started.timeIntervalSince(startedAt) * 1000)) ms after the start")
            } else {
                HomeLog.write("monitor: extension didn't start")
            }
            isCheckingMonitor = false
            updateMonitorHealth()
        }
    }

    private func updateMonitorHealth() {
        let isRunning = DeviceActivityCenter().activities.contains(Penalty.activity)
        let working = isRunning && Penalty.intervalStartedAt.map { Date().timeIntervalSince($0) < 26 * 3600 } == true
        if working != isMonitorWorking {
            isMonitorWorking = working
        }
    }

    // Diagnostics (build 89: the extension starts, but no minute mark arrives): what was registered,
    // what iOS lists back, and the saved selection the events were made from.
    private func logRegistered(_ events: [DeviceActivityEvent.Name: DeviceActivityEvent], center: DeviceActivityCenter) {
        let minutes = events.values.compactMap(\.threshold.minute).sorted()
        let apps = Set(events.values.map(\.applications.count)).sorted().map(String.init).joined(separator: "/")
        let thresholds = minutes.first.map { "\($0)–\(minutes.last ?? $0) min" } ?? "none"
        HomeLog.write("monitor: registered \(events.count) event(s), thresholds \(thresholds), \(apps) app(s) each; "
            + "iOS lists \(center.events(for: Penalty.activity).count) event(s); " + Self.savedSelectionDescription)
    }

    private static var savedSelectionDescription: String {
        guard let saved = Penalty.selection else { return "no saved selection" }
        return "saved selection: \(saved.applicationTokens.count) app(s), \(saved.categoryTokens.count) categories, "
            + "\(saved.webDomainTokens.count) web domain(s)"
    }

    // At launch: what iOS has scheduled (build 87: started, but the extension never ran).
    private static func logActivities() {
        let center = DeviceActivityCenter()
        let names = center.activities.map(\.rawValue).sorted().joined(separator: ", ")
        let ours = center.schedule(for: Penalty.activity).map { schedule in
            "scheduled \(time(schedule.intervalStart))–\(time(schedule.intervalEnd))" + (schedule.repeats ? ", repeats" : "")
        } ?? "no schedule"
        let started = Penalty.intervalStartedAt.map { $0.formatted(.dateTime.month().day().hour().minute().second()) } ?? "never"
        HomeLog.write("monitor: activities [\(names)], \(Penalty.activity.rawValue): \(ours), \(center.events(for: Penalty.activity).count) event(s), "
            + "interval last started \(started); " + savedSelectionDescription)
    }

    private static func time(_ components: DateComponents) -> String {
        String(format: "%02d:%02d", components.hour ?? 0, components.minute ?? 0)
    }

    // Only Instagram's time after monitoring started counts.
    private static func event(applications: Set<ApplicationToken>, minutes: Int) -> DeviceActivityEvent {
        let threshold = DateComponents(minute: minutes)
        if #available(iOS 17.4, *) {
            return DeviceActivityEvent(applications: applications, threshold: threshold, includesPastActivity: false)
        }
        return DeviceActivityEvent(applications: applications, threshold: threshold)
    }

    // For the shield's "Open Unreel" notification; iOS asks only once.
    private func requestNotifications() {
        Task {
            let allowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            HomeLog.write("notifications: " + (allowed ? "allowed" : "not allowed"))
        }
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

    // On every foreground (sceneDidBecomeActive → refresh) and status change: the extensions' lines since
    // the last look (at their own times), then the monitor's state when it changed. Debug tool until
    // Phase 7, and the Screen Time lock's health.
    private func logMonitorState() {
        updateMonitorHealth()
        let entries = Penalty.logEntries(after: Self.defaults?.double(forKey: Self.monitorLogReadKey) ?? 0)
        for entry in entries {
            HomeLog.write(entry.line, at: Date(timeIntervalSince1970: entry.time))
        }
        if let last = entries.last {
            Self.defaults?.set(last.time, forKey: Self.monitorLogReadKey)
        }
        let lastEvent = Penalty.lastEvent.map {
            "last event \($0.minute) min at " + $0.time.formatted(.dateTime.month().day().hour().minute().second())
        } ?? "no event yet"
        let state = "monitor: " + (DeviceActivityCenter().activities.contains(Penalty.activity) ? "running" : "not running")
            + ", shield " + (Penalty.isShielded ? "on" : "off") + ", " + lastEvent
        guard state != loggedMonitorState else { return }
        loggedMonitorState = state
        HomeLog.write(state)
    }
}
