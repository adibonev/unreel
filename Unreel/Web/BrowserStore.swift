import Foundation
import Observation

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

    // Whether you have an active story; read from your profile in the Profile tab, nil until then.
    @ObservationIgnored private(set) var ownStoryActive: Bool?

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
        preloadNextTab()
    }

    func didReadOwnStory(active: Bool) {
        guard active != ownStoryActive else { return }
        ownStoryActive = active
        webTabs[.home]?.setOwnStory(active: active)
    }

    // After coming back to the app or posting a story: the Profile tab reloads in the background
    // (not while you're looking at it) and reports the story state again.
    func refreshOwnStoryState() {
        guard selectedTab != .profile else { return }
        webTabs[.profile]?.reload()
    }

    func didShowFirstPage() {
        preloadNextTab()
    }

    // After Home has drawn, loads the other tabs in the background one at a time,
    // each after the previous one has drawn, so the first switch to them is instant.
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
