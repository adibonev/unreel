import WebKit
import XCTest
@testable import Unreel

// Runs the real filters (content rules + FilterScript.js) in WebKit against the
// structure-only captures in Fixtures/, using the assertions in Fixtures/expectations.json.
@MainActor
final class FilterTests: XCTestCase {
    private struct Expectation: Decodable {
        let hidden: [String]
        let visible: [String]
        // Optional exact number of matches per selector.
        let counts: [String: Int]?
        // Optional: hidden list items that must stay in the layout (infinite scroll needs them).
        let inLayout: [String]?
        // Optional: the story state reported on your own profile.
        let ownStory: Bool?
        let leaves: Bool
    }

    private final class LoadWaiter: NSObject, WKNavigationDelegate {
        var continuation: CheckedContinuation<Void, Never>?

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            continuation?.resume()
            continuation = nil
        }
    }

    private final class MessageRecorder: NSObject, WKScriptMessageHandler {
        var didLeave = false
        var ownStory: Bool?
        var dmBadge: String?

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            switch body["type"] as? String ?? "" {
            case "leave": didLeave = true
            case "ownStory": ownStory = body["active"] as? Bool
            case "dmBadge": dmBadge = body["badge"] as? String
            default: break
            }
        }
    }

    func testRoutes() async {
        let filters = await FilterEngine.load()
        for path in ["/reels/", "/reels/audio/1/", "/reel/abc/", "/user/reel/abc/", "/user/reels/", "/explore/", "/explore/abc/"] {
            XCTAssertTrue(filters.blocksRoute(path), path)
        }
        for path in ["/", "/user/", "/p/abc/", "/user/p/abc/", "/explore/search/", "/explore/search/keyword/",
                     "/explore/tags/x/", "/explore/locations/1/", "/direct/inbox/", "/direct/t/1/", "/stories/user/1/",
                     // Post and story creation must always work.
                     "/create/story/", "/create/select/", "/create/style/", "/create/details/", "/stories/create/",
                     // Notifications must stay reachable (Instagram's own errors there aren't ours).
                     "/notifications/"] {
            XCTAssertFalse(filters.blocksRoute(path), path)
        }
    }

    func testAppLinks() async {
        let filters = await FilterEngine.load()
        for link in ["instagram://user?username=x", "itms-apps://apps.apple.com/app/id389801252", "https://apps.apple.com/app/id389801252"] {
            XCTAssertTrue(filters.blocksAppLink(URL(string: link)!), link)
        }
        for link in ["https://www.instagram.com/", "https://example.com/"] {
            XCTAssertFalse(filters.blocksAppLink(URL(string: link)!), link)
        }
    }

    func testFixtures() async throws {
        let filters = await FilterEngine.load()
        let fixtures = try XCTUnwrap(Bundle(for: FilterTests.self).url(forResource: "Fixtures", withExtension: nil))
        let expectations = try JSONDecoder().decode(
            [String: Expectation].self,
            from: Data(contentsOf: fixtures.appendingPathComponent("expectations.json"))
        )
        XCTAssertFalse(expectations.isEmpty)

        for (name, expectation) in expectations.sorted(by: { $0.key < $1.key }) {
            var html = try String(contentsOf: fixtures.appendingPathComponent(name), encoding: .utf8)
            // Captures are taken with the filters on; drop our own marks so the test starts clean.
            html = html.replacingOccurrences(of: #" data-unreel-hidden="[^"]*""#, with: "", options: .regularExpression)
            let pathRange = try XCTUnwrap(html.range(of: #"(?<=<!-- )\S+(?= -->)"#, options: .regularExpression), name)
            let baseURL = try XCTUnwrap(URL(string: "https://www.instagram.com" + html[pathRange]))

            let errors = try await check(html: html, baseURL: baseURL, expectation: expectation, filters: filters)
            XCTAssertEqual(errors, [], name)
        }
    }

    // Build 65: the first posts of Following were all Reels, so nothing showed under the stories and
    // Instagram never loaded more. The nudge's trigger: the posts on show end above the screen's bottom
    // (at the top of the page) while Instagram's loader after the feed list is below it.
    func testFeedNudgeTrigger() async throws {
        let filters = await FilterEngine.load()
        let fixtures = try XCTUnwrap(Bundle(for: FilterTests.self).url(forResource: "Fixtures", withExtension: nil))
        let html = try String(contentsOf: fixtures.appendingPathComponent("home-following-top.html"), encoding: .utf8)
            .replacingOccurrences(of: #" data-unreel-hidden="[^"]*""#, with: "", options: .regularExpression)
        let baseURL = try XCTUnwrap(URL(string: "https://www.instagram.com/"))
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }

        let result = try await page.webView.callAsyncJavaScript(
            """
            // Without Instagram's CSS, svg, canvas and iframe default to 300x150: text only, so the
            // positions are the structure's.
            for (const element of document.querySelectorAll("svg, canvas, img, video, iframe")) element.style.display = "none";
            // The story tray's layout isn't what's tested.
            const tray = document.querySelector('[data-pagelet="story_tray"]');
            if (tray) tray.style.display = "none";
            const list = document.querySelector("[data-unreel-feed-list]");
            if (!list) return { error: "no feed list" };
            // Two Reels (collapsed by the filters) and one post: the post goes too.
            const post = [...list.querySelectorAll("article")].find(a => !a.querySelector('a[href*="/reel/"]'));
            if (!post) return { error: "no post" };
            post.style.display = "none";
            const loaderOnScreen = window.__unreelFeedNeedsMore();
            // Instagram's padding for posts not shown yet puts its loader below the screen.
            list.style.paddingBottom = "3000px";
            const short = window.__unreelFeedNeedsMore();
            // A post on show that reaches below the screen.
            post.style.display = "block";
            post.style.height = "2000px";
            const filled = window.__unreelFeedNeedsMore();
            return { loaderOnScreen: loaderOnScreen, short: short, filled: filled };
            """,
            contentWorld: .defaultClient
        )
        let results = try XCTUnwrap(result as? [String: Any])
        XCTAssertNil(results["error"], "\(results)")
        XCTAssertEqual(results["loaderOnScreen"] as? Bool, false, "loader right after the collapsed posts")
        XCTAssertEqual(results["short"] as? Bool, true, "all posts hidden, loader below the screen")
        XCTAssertEqual(results["filled"] as? Bool, false, "a post on show fills the screen")
    }

    // The Messages tab badge: Instagram's unread DM count in its hidden nav, read structurally. The
    // capture masks the count as "x", so it reads as a dot; an unread count is reported to the app at
    // once, a page's first "none" only after 3 s on screen.
    func testDMBadge() async throws {
        let filters = await FilterEngine.load()
        let fixtures = try XCTUnwrap(Bundle(for: FilterTests.self).url(forResource: "Fixtures", withExtension: nil))
        let baseURL = try XCTUnwrap(URL(string: "https://www.instagram.com/"))
        let cases: [(name: String, badge: String, reported: String?)] = [
            ("home-dm-unread.html", "dot", "dot"),
            ("home-following-top.html", "none", nil),
        ]
        for (name, expected, reported) in cases {
            let html = try String(contentsOf: fixtures.appendingPathComponent(name), encoding: .utf8)
                .replacingOccurrences(of: #" data-unreel-hidden="[^"]*""#, with: "", options: .regularExpression)
            let page = await load(html: html, baseURL: baseURL, filters: filters)
            let badge = try await page.webView.callAsyncJavaScript("return window.__unreelDmBadge();", contentWorld: .defaultClient)
            page.close()
            XCTAssertEqual(badge as? String, expected, name)
            XCTAssertEqual(page.recorder.dmBadge, reported, name)
        }
    }

    @MainActor
    private struct LoadedPage {
        let webView: WKWebView
        let window: UIWindow
        let recorder: MessageRecorder
        let contentController: WKUserContentController

        func close() {
            contentController.removeAllScriptMessageHandlers()
            window.isHidden = true
        }
    }

    // The fixture with the real filters, in a window (so layout and requestAnimationFrame run like on
    // device), after 1 s for the observer passes (throttled to one every 125 ms).
    private func load(html: String, baseURL: URL, filters: FilterEngine) async -> LoadedPage {
        let contentController = WKUserContentController()
        if let ruleList = filters.ruleList {
            contentController.add(ruleList)
        }
        contentController.addUserScript(filters.userScript)
        let recorder = MessageRecorder()
        contentController.add(recorder, contentWorld: .defaultClient, name: FilterEngine.messageName)

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        configuration.websiteDataStore = .nonPersistent()

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let webView = WKWebView(frame: window.bounds, configuration: configuration)
        window.addSubview(webView)
        window.isHidden = false

        let waiter = LoadWaiter()
        webView.navigationDelegate = waiter
        await withCheckedContinuation { continuation in
            waiter.continuation = continuation
            webView.loadHTMLString(html, baseURL: baseURL)
        }
        _ = try? await webView.callAsyncJavaScript("await new Promise(r => setTimeout(r, 1000));", contentWorld: .page)
        return LoadedPage(webView: webView, window: window, recorder: recorder, contentController: contentController)
    }

    private func check(html: String, baseURL: URL, expectation: Expectation, filters: FilterEngine) async throws -> [String] {
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }
        let webView = page.webView
        let recorder = page.recorder

        let result = try await webView.callAsyncJavaScript(
            """
            // Collapsed list items keep a 2px box but are invisible (opacity 0 on them or an ancestor).
            const transparent = el => { for (let n = el; n; n = n.parentElement) { if (getComputedStyle(n).opacity === "0") return true; } return false; };
            const isHidden = el => el.getClientRects().length === 0 || getComputedStyle(el).visibility === "hidden" || transparent(el);
            const errors = [];
            for (const selector of hidden) {
              const elements = [...document.querySelectorAll(selector)];
              if (!elements.length) errors.push("no match: " + selector);
              elements.forEach((el, i) => { if (!isHidden(el)) errors.push("not hidden: " + selector + " #" + i); });
            }
            for (const selector of visible) {
              const elements = [...document.querySelectorAll(selector)];
              if (!elements.length) errors.push("no match: " + selector);
              elements.forEach((el, i) => { if (isHidden(el)) errors.push("hidden: " + selector + " #" + i); });
            }
            for (const selector of inLayout) {
              const elements = [...document.querySelectorAll(selector)];
              if (!elements.length) errors.push("no match: " + selector);
              elements.forEach((el, i) => { if (el.getClientRects().length === 0) errors.push("not in layout: " + selector + " #" + i); });
            }
            // Dialogs (e.g. the "+" menu, the post/story editor) must never be hidden by a rule.
            [...document.querySelectorAll('[role="dialog"]')].forEach((el, i) => {
              if (isHidden(el)) errors.push("dialog hidden #" + i);
            });
            for (const [selector, count] of Object.entries(counts)) {
              const actual = document.querySelectorAll(selector).length;
              if (actual !== count) errors.push("count " + actual + " != " + count + ": " + selector);
            }
            return errors;
            """,
            arguments: ["hidden": expectation.hidden, "visible": expectation.visible, "counts": expectation.counts ?? [:], "inLayout": expectation.inLayout ?? []],
            contentWorld: .page
        )

        var errors = result as? [String] ?? ["no result"]
        if recorder.didLeave != expectation.leaves {
            errors.append("leaves: expected \(expectation.leaves)")
        }
        if let ownStory = expectation.ownStory, recorder.ownStory != ownStory {
            errors.append("ownStory: expected \(ownStory), got \(String(describing: recorder.ownStory))")
        }
        return errors
    }
}
