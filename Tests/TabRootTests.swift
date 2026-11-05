import Foundation
import Testing
@testable import Unreel

// Re-tapping a tab goes back to its own page unless it's already there (build 81: Home re-tapped on
// /notifications/ only scrolled). The decision is by URL path, never by page text.
@MainActor
struct TabRootTests {
    @Test func homeInBothFeeds() throws {
        for feed in [BrowserStore.HomeFeed.friendsFirst, .newestFirst] {
            let root = try #require(BrowserStore.rootPath(of: .home, homeFeed: feed, username: nil))
            let path = try #require(URL(string: "https://www.instagram.com" + root)).path(percentEncoded: true)
            #expect(BrowserStore.isRoot(path, of: .home, username: nil), "\(feed)")
        }
        #expect(BrowserStore.rootPath(of: .home, homeFeed: .friendsFirst, username: nil) == "/")
        #expect(BrowserStore.rootPath(of: .home, homeFeed: .newestFirst, username: nil) == "/?variant=following")
        for path in ["/notifications/", "/p/abc/", "/stories/user/1/", "/user/"] {
            #expect(!BrowserStore.isRoot(path, of: .home, username: nil), "\(path)")
        }
    }

    @Test func search() {
        #expect(BrowserStore.isRoot("/explore/search/", of: .search, username: nil))
        for path in ["/explore/search/keyword/", "/explore/tags/x/", "/user/", "/p/abc/"] {
            #expect(!BrowserStore.isRoot(path, of: .search, username: nil), "\(path)")
        }
    }

    @Test func messages() {
        #expect(BrowserStore.isRoot("/direct/inbox/", of: .messages, username: nil))
        for path in ["/direct/t/1/", "/direct/new/", "/direct/requests/"] {
            #expect(!BrowserStore.isRoot(path, of: .messages, username: nil), "\(path)")
        }
    }

    @Test func profile() {
        #expect(BrowserStore.rootPath(of: .profile, homeFeed: .friendsFirst, username: "me") == "/me/")
        #expect(BrowserStore.isRoot("/me/", of: .profile, username: "me"))
        #expect(BrowserStore.isRoot("/me", of: .profile, username: "me"))
        for path in ["/me/tagged/", "/someone/", "/stories/me/1/", "/p/abc/"] {
            #expect(!BrowserStore.isRoot(path, of: .profile, username: "me"), "\(path)")
        }
        // Not logged in: no profile page yet.
        #expect(!BrowserStore.isRoot("/me/", of: .profile, username: nil))
    }
}
