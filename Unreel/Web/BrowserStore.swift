import Foundation
import Observation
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

    private static let usernameKey = "username"
    private static let preloadOrder: [Tab] = [.messages, .search, .profile]

    private(set) var selectedTab: Tab = .home
    private(set) var webTabs: [Tab: WebTab] = [:]
    private(set) var username: String? = UserDefaults.standard.string(forKey: usernameKey)

    // Whether you have an active story; read from your profile in the Profile tab, nil while unknown.
    @ObservationIgnored private(set) var ownStoryActive: Bool?
    // Set when the state may be outdated (back in the app); the Profile tab reloads when you open it.
    @ObservationIgnored private var ownStoryStale = false
    @ObservationIgnored private var preloadTask: Task<Void, Never>?

    @ObservationIgnored private(set) var filters: FilterEngine?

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
    // have no tab bar; logged-out pages need the whole screen. The web view always runs to the bottom
    // edge under the floating bar, so hiding it frees the full height.
    var isTabBarHidden: Bool {
        guard let path = selectedWebTab?.path else { return false }
        return (selectedTab == .messages && path.hasPrefix("/direct/t/"))
            || path.hasPrefix("/stories/")
            || Self.loggedOutPaths.contains { path.hasPrefix($0) }
    }

    init() {
        Task {
            let filters = await FilterEngine.load()
            self.filters = filters
            webTabs[.home] = WebTab(tab: .home, path: rootPath(of: .home)!, store: self, filters: filters)
        }
    }

    func select(_ tab: Tab) {
        if tab == selectedTab {
            selectedWebTab?.scrollToTop()
        } else {
            open(tab, path: nil)
        }
        // The only re-check of your story state that reloads a page: when you open Profile anyway.
        if tab == .profile, ownStoryStale {
            ownStoryStale = false
            webTabs[.profile]?.reload()
        }
    }

    // Selects `tab`, creating it if needed; a `path` is loaded unless the tab already shows it.
    func open(_ tab: Tab, path: String?) {
        if let webTab = webTabs[tab] {
            if let path, path != webTab.path {
                webTab.load(path: path)
            }
        } else {
            guard let filters, let path = path ?? rootPath(of: tab) else { return }
            webTabs[tab] = WebTab(tab: tab, path: path, store: self, filters: filters)
        }
        selectedTab = tab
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
        webTabs[.profile]?.load(path: "/\(newUsername)/")
        schedulePreload()
    }

    func didReadOwnStory(active: Bool) {
        guard active != ownStoryActive else { return }
        ownStoryActive = active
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
        ownStoryActive = nil
        ownStoryStale = true
        webTabs[.home]?.setOwnStory(active: nil)
    }

    func didShowFirstPage() {
        schedulePreload()
    }

    // Loads the other tabs in the background one at a time after Home: each starts 2 s after the
    // previous one has drawn, and only while you're not touching or scrolling the current tab.
    private func schedulePreload() {
        guard preloadTask == nil else { return }
        preloadTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            while let self, self.isUserScrolling {
                try? await Task.sleep(for: .seconds(1))
            }
            self?.preloadTask = nil
            self?.preloadNextTab()
        }
    }

    private var isUserScrolling: Bool {
        guard let scrollView = selectedWebTab?.webView.scrollView else { return false }
        return scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating
    }

    private func preloadNextTab() {
        guard let filters, !DebugSwitches.preloadOff, webTabs[.home]?.isPageVisible == true else { return }
        for tab in Self.preloadOrder {
            if let webTab = webTabs[tab] {
                guard webTab.isPageVisible else { return }
                continue
            }
            guard let path = rootPath(of: tab) else { return }
            webTabs[tab] = WebTab(tab: tab, path: path, store: self, filters: filters)
            return
        }
    }

    func rootPath(of tab: Tab) -> String? {
        switch tab {
        // Following only: plain "/" is the "For you" feed of suggested posts and reels.
        // (Phase 5's "suggested posts" toggle will decide this.)
        case .home: "/?variant=following"
        case .search: "/explore/search/"
        case .messages: "/direct/inbox/"
        case .profile: username.map { "/\($0)/" }
        }
    }
}
