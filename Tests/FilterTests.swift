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

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            switch body["type"] as? String ?? "" {
            case "leave": didLeave = true
            case "ownStory": ownStory = body["active"] as? Bool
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

    private func check(html: String, baseURL: URL, expectation: Expectation, filters: FilterEngine) async throws -> [String] {
        let contentController = WKUserContentController()
        if let ruleList = filters.ruleList {
            contentController.add(ruleList)
        }
        contentController.addUserScript(filters.userScript)
        let recorder = MessageRecorder()
        contentController.add(recorder, contentWorld: .defaultClient, name: FilterEngine.messageName)
        defer { contentController.removeAllScriptMessageHandlers() }

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        configuration.websiteDataStore = .nonPersistent()

        // In a window, so layout and requestAnimationFrame run like on device.
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let webView = WKWebView(frame: window.bounds, configuration: configuration)
        window.addSubview(webView)
        window.isHidden = false
        defer { window.isHidden = true }

        let waiter = LoadWaiter()
        webView.navigationDelegate = waiter
        await withCheckedContinuation { continuation in
            waiter.continuation = continuation
            webView.loadHTMLString(html, baseURL: baseURL)
        }

        // Let the observer passes run (throttled to one every 125 ms).
        _ = try await webView.callAsyncJavaScript(
            "await new Promise(r => setTimeout(r, 1000));",
            contentWorld: .page
        )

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
