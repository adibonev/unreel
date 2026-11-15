import Foundation
import Observation
import UIKit
import WebKit

// Owns one long-lived WebTab per native tab; tabs are created on first selection.
@MainActor
@Observable
final class BrowserStore {
    enum Tab: String, CaseIterable {
        case home
        case search
        case messages
        case profile
    }

    // Home's feed (owner, 2026-11-05). Friends first (default): Instagram's ranked home, friends' posts
    // and stories first like the app, with Reels and suggested posts hidden and ads kept. Newest first:
    // Following, chronological, no ads, no Reels. Equally strict, so switching is free and at once.
    enum HomeFeed: String {
        case friendsFirst
        case newestFirst
    }

    // Instagram's unread DM count for the Messages tab (see the filter script's reportDmBadge).
    enum DMBadge: Equatable {
        case none
        case dot
        case count(String)
    }

    private static let usernameKey = "username"
    private static let ownStoryActiveKey = "ownStoryActive"
    private static let ownStoryReadAtKey = "ownStoryReadAt"
    private static let appGroupDefaults = UserDefaults(suiteName: "group.com.adi.unreel")
    private static let preloadOrder: [Tab] = [.messages, .search, .profile]
    // At most this long after Home's first draw, the preloads stop waiting for its first post image.
    private static let preloadWaitForHomeContent: TimeInterval = 10
    private static let dmBadgeDelay: TimeInterval = 2
    private static let homeFeedKey = "homeFeed"
    // Build 73: Home re-tapped 1.1–2.9 s after a return (likely a second tap on Instagram's icon) sent
    // the feed to the top.
    private static let reTapGrace: Duration = .seconds(3)

    private(set) var selectedTab: Tab = .home
    // Phase 6a: Unreel's own screen, the tab in the middle (where Instagram has Reels). It covers the
    // web views, which stay where they are; selectedTab is still the web tab under it.
    private(set) var showsUnreel = false
    private(set) var homeFeed = HomeFeed(rawValue: UserDefaults.standard.string(forKey: homeFeedKey) ?? "") ?? .friendsFirst
    private(set) var webTabs: [Tab: WebTab] = [:]
    private(set) var username: String? = UserDefaults.standard.string(forKey: usernameKey)
    // From the pages with Instagram's nav (Home, Search, Profile; the inbox and chats have none). Each
    // page reports only its own changes, so the latest report wins.
    private(set) var dmBadge = DMBadge.none
    // The latest report while it waits to be shown (see didReadDMBadge).
    @ObservationIgnored private var pendingDMBadge: (text: String, badge: DMBadge, since: Date)?

    // Whether you have an active story; read from your profile in the Profile tab, nil while unknown.
    // At launch it's the last read if that's under 24 h old (a story's lifetime), so Home's circle
    // has its ring from the first draw; Profile corrects it when it loads (it may load minutes later).
    @ObservationIgnored private(set) var ownStoryActive: Bool?
    // Set when the state may be outdated (back in the app); the Profile tab reloads when you open it.
    @ObservationIgnored private var ownStoryStale = false
    @ObservationIgnored private var preloadScheduled = false
    // A preload came due in the background: it waits for the foreground (build 88: preloads started
    // after "app background" were all blocked by protection's web filter, error 105).
    @ObservationIgnored private var preloadWaitsForForeground = false
    @ObservationIgnored private var loggedPreloadWaitsForHome = false
    // Your story is open in the Profile tab because you tapped Home's circle; back to Home when you
    // close it. Set only once it opened, so our own loads of Profile never count as closing it.
    @ObservationIgnored private var ownStoryFromCircle = false
    // While a tap on the circle is opening your story (until the result, at most 8 s), more taps are ignored.
    @ObservationIgnored private var ownStoryOpeningSince: Date?
    // Debug tool (until Phase 7): whether Profile has been opened since launch (for the URL log).
    @ObservationIgnored private var profileOpened = false
    // The last return to the foreground (or launch), for the Home re-tap grace.
    @ObservationIgnored private var returnedAt: ContinuousClock.Instant?

    @ObservationIgnored private(set) var filters: FilterEngine?

    // MARK: Login (owner, 2026-11-14)

    // Whether Instagram's session cookie (sessionid) is in the shared cookie store; nil until it's read.
    // While logged out only one web view loads Instagram, the one on the login page: no preloads, no
    // reloads of other tabs, no other tab started, until the login succeeds. Several web views on login
    // pages at once share the cookies and could change each other's csrftoken or session mid-login.
    // Observed: onboarding's login step goes on once it's true (D4 flow).
    private(set) var isLoggedIn: Bool?
    // Our own message over the login page after Instagram's "/?e=<code>": a failed login (a wrong
    // password, build 117) that Instagram ends there with no message.
    private(set) var showsLoginError = false
    @ObservationIgnored private var cookieWatch: CookieWatch?
    // The watched cookies' values, compared to see which changed; in memory only, never logged.
    @ObservationIgnored private var cookieSnapshot: [String: String]?
    @ObservationIgnored private var isReadingCookies = false
    @ObservationIgnored private var cookiesChangedAgain = false
    // The cookies whose changes go in the URL log (names only, with the time and the open web views).
    private static let watchedCookieNames: Set<String> = ["csrftoken", "mid", "sessionid", "ig_did"]

    // Nil only until the filters are ready, so no page ever loads unfiltered.
    var selectedWebTab: WebTab? {
        webTabs[selectedTab]
    }

    var createdWebTabs: [WebTab] {
        Tab.allCases.compactMap { webTabs[$0] }
    }

    var visibleTabs: [Tab] {
        Tab.allCases.filter { $0 != .profile || username != nil }
    }

    static let loggedOutPaths = ["/accounts/login", "/accounts/emailsignup", "/accounts/signup", "/accounts/password/", "/challenge/"]

    // Like the native app, an open chat and the story viewer (/stories/<user>/…, /stories/highlights/…)
    // have no tab bar; logged-out pages need the whole screen, Instagram's sheets (Share, "+") too. The web view always runs to the bottom
    // edge under the floating bar, so hiding it frees the full height.
    // The tab on screen shows one of Instagram's login pages (D5: no milestone over it).
    var isOnLoginPage: Bool {
        guard let path = selectedWebTab?.path else { return false }
        return Self.loggedOutPaths.contains { path.hasPrefix($0) }
    }

    var isTabBarHidden: Bool {
        guard !showsUnreel, let webTab = selectedWebTab else { return false }
        let path = webTab.path
        return webTab.isDialogOpen
            || (selectedTab == .messages && path.hasPrefix("/direct/t/"))
            || path.hasPrefix("/stories/")
            || Self.loggedOutPaths.contains { path.hasPrefix($0) }
    }

    init() {
        NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.didReceiveMemoryWarning()
            }
        }
        // Debug tool (until Phase 7): the visible tab's page counts in the URL log.
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, UIApplication.shared.applicationState == .active else { return }
                self.selectedWebTab?.logPageCounts()
            }
        }
        let watch = CookieWatch { [weak self] in
            self?.cookiesDidChange()
        }
        WKWebsiteDataStore.default().httpCookieStore.add(watch)
        cookieWatch = watch
        cookiesDidChange()
        let lastRead = Self.lastOwnStoryRead()
        ownStoryActive = lastRead?.active
        PINToggles.shared.onChange = { [weak self] in
            self?.applyPINToggles()
        }
        Task {
            let filters = await FilterEngine.load(togglesOn: PINToggles.shared.on)
            self.filters = filters
            webTabs[.home] = WebTab(tab: .home, path: rootPath(of: .home)!, store: self, filters: filters, reason: "start")
            webTabs[.home]?.logEvent(lastRead.map {
                "own story at start: \($0.active ? "active" : "none") (read \(Int(-$0.readAt.timeIntervalSinceNow / 60)) min ago)"
            } ?? "own story at start: unknown (no read in the last 24 h)")
            HomeLog.sink = { [weak self] line, time in
                self?.webTabs[.home]?.logEvent(line, at: time)
            }
        }
    }

    private static func lastOwnStoryRead() -> (active: Bool, readAt: Date)? {
        guard let defaults = appGroupDefaults,
              let active = defaults.object(forKey: ownStoryActiveKey) as? Bool,
              let readAt = defaults.object(forKey: ownStoryReadAtKey) as? Date,
              Date().timeIntervalSince(readAt) < 24 * 60 * 60 else { return nil }
        return (active, readAt)
    }

    func selectUnreel() {
        guard !showsUnreel else { return }
        showsUnreel = true
        logEvent("tab \(selectedTab.rawValue) → unreel")
    }

    func select(_ tab: Tab) {
        // Leaving Unreel's screen for the web tab under it is a switch, not a re-tap.
        if showsUnreel {
            showsUnreel = false
            if tab == selectedTab {
                logEvent("tab unreel → \(tab.rawValue)")
                return
            }
        }
        let wasPreloaded = webTabs[tab] != nil
        // An unloaded tab is going back to its page; a reload now would reload about:blank instead.
        let wasUnloaded = webTabs[tab]?.unloadedPath != nil
        if tab == selectedTab {
            if tab == .home, let returnedAt, ContinuousClock.now - returnedAt < Self.reTapGrace {
                selectedWebTab?.logEvent("home re-tap ignored, \(Int((ContinuousClock.now - returnedAt) / .milliseconds(1))) ms after return")
                return
            }
            let username = username
            if let webTab = selectedWebTab, !Self.isRoot(webTab.path, of: tab, username: username), let root = rootPath(of: tab) {
                webTab.goToRoot(root) { Self.isRoot($0, of: tab, username: username) }
            } else {
                selectedWebTab?.scrollToTop()
            }
        } else {
            open(tab, path: nil)
        }
        guard tab == .profile else { return }
        // The only re-check of your story state that reloads a page: when you open Profile anyway.
        if ownStoryStale, !wasUnloaded {
            ownStoryStale = false
            webTabs[.profile]?.reload(reason: "story check (opened Profile)")
        } else if !profileOpened, wasPreloaded {
            webTabs[.profile]?.logEvent("story check skipped (fresh)")
        }
        profileOpened = true
    }

    // Selects `tab`, creating it if needed; a `path` is loaded unless the tab already shows it. While
    // logged out the tab on the login page is the only one (see isLoggedIn).
    func open(_ tab: Tab, path: String?) {
        if isLoggedIn == false, tab != selectedTab {
            selectedWebTab?.logEvent("logged out: \(tab.rawValue) waits for the login")
            return
        }
        if let webTab = webTabs[tab] {
            if let path, path != webTab.path {
                webTab.load(path: path, reason: "opened from another tab")
            } else {
                webTab.reloadIfTerminated()
            }
        } else {
            guard let filters, let path = path ?? rootPath(of: tab) else { return }
            webTabs[tab] = WebTab(tab: tab, path: path, store: self, filters: filters, reason: "opened")
        }
        // Debug tool (until Phase 7): a change without another reason logged just before is a tab bar tap.
        if tab != selectedTab {
            logEvent("tab \(selectedTab.rawValue) → \(tab.rawValue)")
        }
        selectedTab = tab
        // Never a story left playing in a hidden Profile tab.
        if tab != .profile, let username {
            ownStoryFromCircle = false
            webTabs[.profile]?.leaveStories(to: "/\(username)/")
        }
    }

    // The tab that owns an Instagram path when it's opened from another tab.
    func owner(ofPath path: String) -> Tab? {
        if path == "/" {
            return .home
        }
        if path.hasPrefix("/direct/") {
            return .messages
        }
        if let username, path == "/\(username)/" || path == "/\(username)" {
            return .profile
        }
        return nil
    }

    func didReadUsername(_ newUsername: String) {
        guard newUsername != username else { return }
        username = newUsername
        UserDefaults.standard.set(newUsername, forKey: Self.usernameKey)
        webTabs[.profile]?.load(path: "/\(newUsername)/", reason: "username changed")
        schedulePreload()
    }

    // A message arriving in the chat on screen counts as unread in Instagram's nav for 0.3–1.6 s
    // before Instagram marks it read (build 67, also on some foregrounds). So a new or higher badge
    // is shown only once it has stayed for 2 s; a lower one (a chat read) at once.
    func didReadDMBadge(_ text: String, from tab: Tab) {
        webTabs[.home]?.logEvent("dm badge: \(text) (\(tab.rawValue))")
        let badge: DMBadge = switch text {
        case "none": .none
        case "dot": .dot
        default: .count(text)
        }
        if let pending = pendingDMBadge {
            guard badge != pending.badge else { return }
            pendingDMBadge = nil
            if Self.rank(badge) <= Self.rank(dmBadge) {
                let milliseconds = Int(Date.now.timeIntervalSince(pending.since) * 1000)
                webTabs[.home]?.logEvent("dm badge: \(pending.text) ignored, gone after \(milliseconds) ms")
            }
        }
        if Self.rank(badge) > Self.rank(dmBadge) {
            let since = Date.now
            pendingDMBadge = (text, badge, since)
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.dmBadgeDelay) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, let pending = self.pendingDMBadge, pending.since == since else { return }
                    self.pendingDMBadge = nil
                    self.dmBadge = pending.badge
                }
            }
        } else if badge != dmBadge {
            dmBadge = badge
        }
    }

    // For the delay: none 0, a dot 1 (at least one unread), else the count ("9+" as 9).
    private static func rank(_ badge: DMBadge) -> Int {
        switch badge {
        case .none: 0
        case .dot: 1
        case .count(let text): Int(text.filter { $0 != "+" }) ?? 1
        }
    }

    func didReadOwnStory(active: Bool) {
        Self.appGroupDefaults?.set(active, forKey: Self.ownStoryActiveKey)
        Self.appGroupDefaults?.set(Date(), forKey: Self.ownStoryReadAtKey)
        guard active != ownStoryActive else { return }
        ownStoryActive = active
        webTabs[.home]?.logEvent("own story read in Profile: \(active ? "active" : "none")")
        webTabs[.home]?.setOwnStory(active: active)
    }

    // Back in the app: the story may have expired or been posted elsewhere. No background reload
    // (a whole Profile page load stalled the other tabs); it's re-checked when you open Profile.
    func markOwnStoryStale() {
        ownStoryStale = true
    }

    // After the story editor (posted or cancelled): Home's circle tries your story and falls back to
    // the "+" menu, which is right either way, until Profile reports again.
    func setOwnStoryUnknown() {
        Self.appGroupDefaults?.removeObject(forKey: Self.ownStoryActiveKey)
        Self.appGroupDefaults?.removeObject(forKey: Self.ownStoryReadAtKey)
        ownStoryActive = nil
        ownStoryStale = true
        webTabs[.home]?.setOwnStory(active: nil)
    }

    // Home's circle (active or unknown story): Instagram only plays your story as part of its own
    // flow, so it opens in the Profile tab with Instagram's avatar story button; Home isn't navigated.
    func openOwnStoryViaProfile() {
        guard let username else { return }
        if let since = ownStoryOpeningSince, Date().timeIntervalSince(since) < 8 {
            webTabs[.home]?.logEvent("own story tap ignored (opening)")
            return
        }
        // Already showing your story: just switch to it (no reload, no story check).
        if let profile = webTabs[.profile], profile.path.hasPrefix("/stories/\(username)/") {
            webTabs[.home]?.logEvent("own story (already open in profile)")
            open(.profile, path: nil)
            ownStoryFromCircle = true
            return
        }
        webTabs[.home]?.logEvent("own story (via profile)")
        ownStoryFromCircle = false
        ownStoryOpeningSince = Date()
        select(.profile)
        guard let profile = webTabs[.profile] else { return }
        profile.openOwnStory(at: "/\(username)/") { [weak self] result in
            self?.didTryOwnStory(result)
        }
    }

    // No story button on your profile: back to Home with the "+" menu open (the file picker can't
    // open without a fresh tap).
    private func didTryOwnStory(_ result: String) {
        ownStoryOpeningSince = nil
        webTabs[.profile]?.logEvent("own story button: \(result)")
        if result == "opened" {
            if selectedTab == .home {
                // Back on Home while it was opening: it plays anyway. After a cold start the opening
                // takes 2–3 s (Profile's first load, then its story ring), and build 51 left the story
                // of a first tap hidden this way.
                open(.profile, path: nil)
            }
            if selectedTab == .profile {
                ownStoryFromCircle = true
            } else if let username {
                // You went to another tab before it opened: don't leave it playing hidden.
                webTabs[.profile]?.leaveStories(to: "/\(username)/")
            }
            return
        }
        if result == "none" {
            didReadOwnStory(active: false)
        }
        open(.home, path: nil)
        webTabs[.home]?.openPlusMenu()
    }

    func didLeaveStories(in tab: Tab) {
        guard tab == .profile, ownStoryFromCircle else { return }
        ownStoryFromCircle = false
        webTabs[.home]?.logEvent("own story closed → home")
        open(.home, path: nil)
    }

    // Hidden tabs free their pages and reload when opened; the visible one keeps its place.
    private func didReceiveMemoryWarning() {
        logEvent("memory warning")
        let unloaded = Tab.allCases.filter { $0 != selectedTab && webTabs[$0]?.unload() == true }
        selectedWebTab?.logEvent("unloaded hidden tabs (memory warning): \(unloaded.isEmpty ? "none" : unloaded.map(\.rawValue).joined(separator: ", "))")
        selectedWebTab?.logPageCounts()
    }

    func didShowFirstPage() {
        schedulePreload()
    }

    // Loads the other tabs in the background one at a time after Home: each starts 2 s after the
    // previous one has drawn, and only while you're not touching or scrolling the current tab
    // (then it checks again every second). A main-queue timer: build 36's Task.sleep didn't wait.
    private func schedulePreload(after delay: TimeInterval = 2) {
        guard !preloadScheduled else { return }
        preloadScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.preloadScheduled = false
                if UIApplication.shared.applicationState != .active {
                    self.preloadWaitsForForeground = true
                    self.selectedWebTab?.logEvent("preload waits: app in background")
                } else if self.isUserScrolling {
                    self.selectedWebTab?.logEvent("preload waits: you are scrolling")
                    self.schedulePreload(after: 1)
                } else {
                    self.preloadNextTab()
                }
            }
        }
    }

    // Free both ways; Home loads its new feed at once.
    func setHomeFeed(_ feed: HomeFeed) {
        guard feed != homeFeed else { return }
        homeFeed = feed
        UserDefaults.standard.set(feed.rawValue, forKey: Self.homeFeedKey)
        HomeLog.write("home feed: " + (feed == .friendsFirst ? "friends first" : "newest first"))
        if let home = webTabs[.home], let path = rootPath(of: .home) {
            home.load(path: path, reason: "home feed changed")
        }
    }

    // SceneDelegate: on launch and every return to the foreground.
    func didReturnToForeground() {
        returnedAt = .now
        if preloadWaitsForForeground {
            preloadWaitsForForeground = false
            selectedWebTab?.logEvent("preload resumes: app in foreground")
            schedulePreload()
        }
    }

    // Phase 5: a PIN toggle changed. The filters are made again without the rules it lifts (or with
    // the ones it no longer lifts) and every tab loads its page again with them.
    private func applyPINToggles() {
        let togglesOn = PINToggles.shared.on
        Task {
            let filters = await FilterEngine.load(togglesOn: togglesOn)
            // A later change is on its way.
            guard togglesOn == PINToggles.shared.on else { return }
            self.filters = filters
            for webTab in createdWebTabs {
                webTab.apply(filters)
            }
        }
    }

    // On every return to the foreground, after protection's web filter is off: tabs it blocked load again.
    func filterDidTurnOff() {
        for webTab in createdWebTabs {
            webTab.filterDidTurnOff()
        }
    }

    // Instagram's cookie consent shows in each tab's web view on its own (build 93: Home, Search and
    // Profile). Answered in one, the other tabs still showing it load again; tabs that never showed
    // it, and the one where it was answered, stay as they are.
    func cookieDialogWasAnswered(in answered: WebTab) {
        guard isLoggedIn == true else {
            answered.logEvent("cookies: answered in \(answered.tab.rawValue), no other tab reloaded (logged out)")
            return
        }
        let others = createdWebTabs.filter { $0 !== answered && $0.isCookieDialogOpen }
        let names = others.map(\.tab.rawValue).joined(separator: ", ")
        answered.logEvent("cookies: answered in \(answered.tab.rawValue), reloading " + (names.isEmpty ? "none" : names))
        for webTab in others {
            webTab.reloadAfterCookieAnswer()
        }
    }

    // The login page's own message after a failed login (WebTab, "/?e=<code>"), and its dismissal.
    func showLoginError() {
        showsLoginError = true
    }

    func dismissLoginError() {
        showsLoginError = false
    }

    // Reads the cookies as they are now (a load of "/" checks this before it's allowed while logged out).
    func checkLoggedIn() async -> Bool {
        await readCookies()
        return isLoggedIn == true
    }

    // Every change in the shared cookie store, read once more after the read in progress if needed.
    private func cookiesDidChange() {
        guard !isReadingCookies else {
            cookiesChangedAgain = true
            return
        }
        isReadingCookies = true
        Task {
            repeat {
                cookiesChangedAgain = false
                await readCookies()
            } while cookiesChangedAgain
            isReadingCookies = false
        }
    }

    private func readCookies() async {
        let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies()
            .filter { $0.domain.hasSuffix("instagram.com") }
        var snapshot: [String: String] = [:]
        for cookie in cookies where Self.watchedCookieNames.contains(cookie.name) {
            snapshot[cookie.name] = cookie.value
        }
        if let old = cookieSnapshot {
            logCookieChanges(from: old, to: snapshot)
        } else {
            let names = snapshot.keys.sorted().joined(separator: ", ")
            HomeLog.write("cookies at start: " + (names.isEmpty ? "none" : names))
        }
        cookieSnapshot = snapshot
        let loggedIn = cookies.contains { $0.name == "sessionid" && !$0.value.isEmpty }
        if loggedIn != isLoggedIn {
            loginStateChanged(from: isLoggedIn, to: loggedIn)
        }
    }

    // Names only (added, changed, gone), with the web views open then and their pages, so a change from
    // another web view during a login shows in the log (Home's, through HomeLog: the first read comes
    // before Home exists).
    private func logCookieChanges(from old: [String: String], to new: [String: String]) {
        var changes: [String] = []
        for name in Self.watchedCookieNames.sorted() {
            switch (old[name], new[name]) {
            case (nil, .some): changes.append("\(name) added")
            case (.some, nil): changes.append("\(name) removed")
            case let (before?, after?) where before != after: changes.append("\(name) changed")
            default: break
            }
        }
        guard !changes.isEmpty else { return }
        let webViews = createdWebTabs.map { "\($0.tab.rawValue) \($0.path)" + ($0.webView.isLoading ? " (loading)" : "") }
        HomeLog.write("cookies: " + changes.joined(separator: ", ") + " | web views: " + (webViews.isEmpty ? "none" : webViews.joined(separator: "; ")))
    }

    // Logged in: the other tabs start (one at a time, as after launch) and our message goes. Logged out
    // (a logout, an expired session): only the tab on screen keeps its page.
    private func loginStateChanged(from old: Bool?, to new: Bool) {
        isLoggedIn = new
        HomeLog.write((new ? "logged in" : "logged out") + (old == nil ? " (at start)" : ""))
        if new {
            showsLoginError = false
            if old == false {
                schedulePreload()
            }
        } else if old == true {
            let unloaded = Tab.allCases.filter { $0 != selectedTab && webTabs[$0]?.unload() == true }
            HomeLog.write("logged out: unloaded " + (unloaded.isEmpty ? "none" : unloaded.map(\.rawValue).joined(separator: ", ")))
        }
    }

    // Debug tool (until Phase 7): app lifecycle in every tab's URL log.
    func logEvent(_ event: String) {
        for webTab in createdWebTabs {
            webTab.logEvent(event)
        }
    }

    private var isUserScrolling: Bool {
        guard let scrollView = selectedWebTab?.webView.scrollView else { return false }
        return scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating
    }

    private func preloadNextTab() {
        guard let filters, !DebugSwitches.preloadOff, let home = webTabs[.home], home.isPageVisible else { return }
        // Logged out: the other tabs start once the login succeeds (loginStateChanged). Not read yet:
        // again in a second.
        guard isLoggedIn == true else {
            if isLoggedIn == nil {
                schedulePreload(after: 1)
            } else {
                selectedWebTab?.logEvent("preload waits: logged out")
            }
            return
        }
        // Not while Home's first post image is still loading (owner, 2026-11-11: the preloads competed
        // with it for network and CPU): checked again every second, at most 10 s after Home's first draw
        // (an empty feed, a login page, or Home hidden before its first post).
        let homeWaited = home.firstDrawAt.map { Date.now.timeIntervalSince($0) >= Self.preloadWaitForHomeContent } ?? false
        guard home.hasShownContent || homeWaited else {
            if !loggedPreloadWaitsForHome {
                loggedPreloadWaitsForHome = true
                selectedWebTab?.logEvent("preload waits: Home's first post image")
            }
            schedulePreload(after: 1)
            return
        }
        for tab in Self.preloadOrder {
            if let webTab = webTabs[tab] {
                guard webTab.isPageVisible else { return }
                continue
            }
            guard let path = rootPath(of: tab) else { return }
            // Debug tool (until Phase 7): in Home's log, next to its load timeline (owner, 2026-11-11).
            if DebugSwitches.measurePerformance {
                webTabs[.home]?.logEvent("preload starts: \(tab.rawValue)")
            }
            webTabs[tab] = WebTab(tab: tab, path: path, store: self, filters: filters, reason: "preload")
            return
        }
    }

    func rootPath(of tab: Tab) -> String? {
        Self.rootPath(of: tab, homeFeed: homeFeed, username: username)
    }

    static func rootPath(of tab: Tab, homeFeed: HomeFeed, username: String?) -> String? {
        switch tab {
        // Plain "/" is Instagram's ranked home ("For you" on the web); Following is chronological.
        case .home: homeFeed == .friendsFirst ? "/" : "/?variant=following"
        case .search: "/explore/search/"
        case .messages: "/direct/inbox/"
        case .profile: username.map { "/\($0)/" }
        }
    }

    // A tab's own page, by its URL path (both Home feeds are "/"): re-tapping the tab there scrolls to
    // the top, anywhere else it goes back to it (like Instagram's app; build 81: Home re-tapped on
    // /notifications/ only scrolled).
    static func isRoot(_ path: String, of tab: Tab, username: String?) -> Bool {
        switch tab {
        case .home: path == "/"
        case .search: path == "/explore/search/"
        case .messages: path == "/direct/inbox/"
        case .profile: username.map { path == "/\($0)/" || path == "/\($0)" } ?? false
        }
    }
}
