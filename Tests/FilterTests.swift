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
        var cookieDialog: Bool?
        var cookiesAnswered = 0
        // "kind id", in the order they came.
        var feedHidden: [String] = []

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            switch body["type"] as? String ?? "" {
            case "leave": didLeave = true
            case "ownStory": ownStory = body["active"] as? Bool
            case "dmBadge": dmBadge = body["badge"] as? String
            case "dialog": cookieDialog = body["cookies"] as? Bool
            case "cookiesAnswered": cookiesAnswered += 1
            case "feedHidden": feedHidden.append("\(body["kind"] as? String ?? "?") \(body["id"] as? String ?? "?")")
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

    // Owner, 2026-11-14 (build 116): "Open Instagram" on the login page went to applink.instagram.com,
    // which iOS handed to the real Instagram app. Every link that opens the app or the App Store is refused,
    // in every tab, always; Instagram's own pages, its link shim and other sites aren't.
    func testAppLinks() async {
        let filters = await FilterEngine.load()
        for link in ["instagram://user?username=x", "instagram-stories://share", "itms-apps://apps.apple.com/app/id389801252",
                     "itms://itunes.apple.com/app/id389801252", "https://apps.apple.com/app/id389801252",
                     "https://applink.instagram.com/?pending_link=https%3A%2F%2Fwww.instagram.com%2F&fall_back_to_web=false"] {
            XCTAssertTrue(filters.blocksAppLink(URL(string: link)!), link)
        }
        for link in ["https://www.instagram.com/", "https://www.instagram.com/accounts/login/", "https://l.instagram.com/?u=https%3A%2F%2Fexample.com",
                     "https://example.com/"] {
            XCTAssertFalse(filters.blocksAppLink(URL(string: link)!), link)
        }
    }

    // The "open in app" link itself is hidden by its href (never by its text) on Instagram's pages.
    func testAppLinkHidden() async throws {
        let filters = await FilterEngine.load()
        let (html, baseURL) = try fixture("home-following-top.html")
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }
        let result = try await page.webView.callAsyncJavaScript(
            """
            const link = document.createElement("a");
            link.href = "https://applink.instagram.com/?pending_link=https%3A%2F%2Fwww.instagram.com%2F&fall_back_to_web=false";
            link.textContent = "x";
            document.body.appendChild(link);
            await new Promise(r => setTimeout(r, 300));
            return link.getClientRects().length;
            """,
            contentWorld: .page
        )
        XCTAssertEqual(result as? Int, 0, "the applink.instagram.com link is still on the page")
    }

    // Owner, 2026-11-14 (build 116): on /auth_platform/recaptcha/ our code made Instagram's reCAPTCHA fail and
    // the login looped. On the login pages nothing of ours runs: the filter script stops at its first line
    // (no <style>, no data-unreel-* marks, none of its functions), and the content rules end with an
    // ignore-previous-rules rule for each, so their links stay as Instagram drew them; only the login form's
    // page (/accounts/login/) has one rule of its own after those, for "get the app" links (see
    // testLoginPageAppLinksHidden). The same page at "/" shows the filters do run there.
    func testLoginPagesUntouched() async throws {
        let filters = await FilterEngine.load()
        let html = """
            <!doctype html><html><head><title>x</title></head><body><main>\
            <a id="store" href="https://apps.apple.com/app/id389801252">x</a>\
            <article><a id="reel" href="/reel/abc/">x</a></article>\
            </main></body></html>
            """
        let pages = ["/accounts/login/", "/auth_platform/recaptcha/?apc=x", "/challenge/x/", "/"]
        for path in pages {
            let baseURL = try XCTUnwrap(URL(string: "https://www.instagram.com" + path))
            let page = await load(html: html, baseURL: baseURL, filters: filters)
            let result = try await page.webView.callAsyncJavaScript(
                """
                const marked = [...document.querySelectorAll("*")].some(el => [...el.attributes].some(a => a.name.startsWith("data-unreel")));
                return {
                  styles: document.querySelectorAll("style").length,
                  marked: marked,
                  script: typeof window.__unreelFilterReport === "function",
                  storeShown: document.getElementById("store").getClientRects().length > 0,
                  reelShown: document.getElementById("reel").getClientRects().length > 0
                };
                """,
                contentWorld: .defaultClient
            )
            page.close()
            let state = try XCTUnwrap(result as? [String: Any], path)
            let isLogin = path != "/"
            XCTAssertEqual(state["script"] as? Bool, !isLogin, "\(path): \(state)")
            XCTAssertEqual((state["styles"] as? Int ?? 0) > 0, !isLogin, "\(path): \(state)")
            XCTAssertEqual(state["storeShown"] as? Bool, isLogin && !path.hasPrefix("/accounts/login/"), "\(path): \(state)")
            XCTAssertEqual(state["reelShown"] as? Bool, isLogin, "\(path): \(state)")
            if isLogin {
                XCTAssertEqual(state["marked"] as? Bool, false, "\(path): \(state)")
            }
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
            let (html, baseURL) = try fixture(name)
            let errors = try await check(html: html, baseURL: baseURL, expectation: expectation, filters: filters)
            XCTAssertEqual(errors, [], name)
        }
    }

    // Phase 5: the PIN toggles. "Reels sent in DMs" on shows only the shared reel in Instagram's DM
    // reel player (dm-thread-reel-open.html: the shared reel, then its suggested reels and a loader for
    // more): everything after the shared one stays hidden and the player isn't closed. "Stories" off
    // hides the tray and profile highlights and blocks the story viewer, never posting a story.
    func testPINToggles() async throws {
        let reelsInDMs = await FilterEngine.load(togglesOn: [.reelsInDMs, .stories])
        let storiesOff = await FilterEngine.load(togglesOn: [])
        let reelBubble = #"div[role="article"]:has(svg path[d^="M22.942 7.464"])"#
        // In home-following-top.html articles #0 and #2 are Reels, collapsed whole (opacity 0) by
        // feedReelPost; the ring is checked on the post that isn't one.
        let post = #"article:not(:has(a[href*="/reel/"], a[href^="/reels/audio/"]))"#
        let cases: [(name: String, filters: FilterEngine, expectation: Expectation)] = [
            ("dm-thread-reel-open.html", reelsInDMs, Expectation(
                hidden: [#"[data-reel-type="suggested"]"#, #"div:has(> [data-reel-type="reshared"]) ~ div"#],
                visible: [#"[data-reel-type="reshared"] video"#, #"[data-reel-type="reshared"] textarea"#],
                counts: ["[data-unreel-clicked]": 0], inLayout: nil, ownStory: nil, leaves: false
            )),
            ("dm-thread.html", reelsInDMs, Expectation(
                hidden: [], visible: [reelBubble, "textarea"], counts: [reelBubble: 2], inLayout: nil, ownStory: nil, leaves: false
            )),
            // The story ring is hidden, the avatar in it isn't.
            ("home-following-top.html", storiesOff, Expectation(
                hidden: [#"[data-pagelet="story_tray"]"#, post + #" [role="button"] > canvas"#],
                visible: ["header", post + #" [role="button"] > span[role="link"]"#], counts: [post: 1], inLayout: nil, ownStory: nil, leaves: false
            )),
            ("profile.html", storiesOff, Expectation(
                hidden: [#"a[href^="/stories/highlights/"]"#, #"main header [role="button"] > canvas"#],
                visible: ["main", #"a[href^="/user/p/"]"#, #"main header [role="button"] > span[role="link"]"#],
                counts: nil, inLayout: nil, ownStory: nil, leaves: false
            )),
        ]
        for (name, filters, expectation) in cases {
            let (html, baseURL) = try fixture(name)
            let errors = try await check(html: html, baseURL: baseURL, expectation: expectation, filters: filters)
            XCTAssertEqual(errors, [], name)
        }

        for path in ["/stories/user/1/", "/stories/highlights/1/"] {
            XCTAssertTrue(storiesOff.blocksRoute(path), path)
            XCTAssertFalse(reelsInDMs.blocksRoute(path), path)
        }
        for path in ["/stories/create/", "/create/story/", "/", "/user/", "/direct/t/1/"] {
            XCTAssertFalse(storiesOff.blocksRoute(path), path)
        }
        // Reels stay blocked whatever the toggles.
        for path in ["/reels/", "/reel/abc/", "/user/reels/"] {
            XCTAssertTrue(reelsInDMs.blocksRoute(path), path)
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

    // Instagram's cookie consent, by structure only (a dialog with the /legal/cookies/ link and its choice
    // buttons; the labels are localized): found in its capture, not in other dialogs ("+" menu, a story's
    // share sheet). When it goes from the page (the user answered), the app hears it once, so it can
    // reload the other tabs still showing it. Nothing in it is clicked.
    func testCookieDialog() async throws {
        let filters = await FilterEngine.load()
        for (name, isCookieDialog) in [("home-cookie-consent-dialog.html", true), ("home-plus-menu-open.html", false),
                                       ("story-shared-post-dialog.html", false)] {
            let (html, baseURL) = try fixture(name)
            let page = await load(html: html, baseURL: baseURL, filters: filters)
            let found = try await page.webView.callAsyncJavaScript("return window.__unreelCookieDialog();", contentWorld: .defaultClient)
            XCTAssertEqual(found as? Bool, isCookieDialog, name)
            XCTAssertEqual(page.recorder.cookieDialog, isCookieDialog, name)
            _ = try await page.webView.callAsyncJavaScript(
                "document.querySelector('[role=\"dialog\"]').remove(); await new Promise(r => setTimeout(r, 600));",
                contentWorld: .page
            )
            page.close()
            XCTAssertEqual(page.recorder.cookiesAnswered, isCookieDialog ? 1 : 0, name)
        }
    }

    // "Hidden today" (owner, 2026-11-09): each Reel and suggested post hidden in Home's feed goes to the
    // app with its post id, once per page however many passes run; shown posts and ads never do.
    func testFeedHidden() async throws {
        let filters = await FilterEngine.load()
        let cases: [(name: String, hidden: [String])] = [
            ("home-following-top.html", ["reel De7gM1FNB4E", "reel De7gOzAvjwh"]),
            ("home-foryou-suggested.html", ["suggested DfUdOV3DGA0"]),
        ]
        for (name, hidden) in cases {
            let (html, baseURL) = try fixture(name)
            let page = await load(html: html, baseURL: baseURL, filters: filters)
            // Two more passes (one a second).
            _ = try? await page.webView.callAsyncJavaScript("await new Promise(r => setTimeout(r, 2100));", contentWorld: .page)
            page.close()
            XCTAssertEqual(page.recorder.feedHidden.sorted(), hidden, name)
        }
    }

    // Instagram's feed windowing re-mounts a post as a new node without our attribute (build 110: the same
    // suggested post collapsed on screen 3 times). A re-mounted suggested post must be collapsed before
    // the next frame (checked right after the MutationObserver's microtask, with no frame in between):
    // whole, by its Follow button; with its header row not filled in yet, by its id (Home counted it as
    // suggested). A post from someone you follow, re-mounted the same way, stays on show.
    func testRemountedSuggestedPost() async throws {
        let filters = await FilterEngine.load()
        let (html, baseURL) = try fixture("home-foryou-suggested.html")
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }

        let result = try await page.webView.callAsyncJavaScript(
            """
            // Hidden today has recorded the posts (once a second).
            await new Promise(r => setTimeout(r, 2100));
            const attribute = "data-unreel-suggested";
            const articles = [...document.querySelectorAll("article")];
            const suggested = articles.find(a => a.hasAttribute(attribute));
            const shown = articles.find(a => !a.hasAttribute(attribute) && !a.querySelector('a[href*="/reel/"]') && a.getBoundingClientRect().height > 3);
            if (!suggested || !shown) return { error: "fixture changed: suggested " + !!suggested + ", shown " + !!shown };
            const remount = (article, emptyHeader) => {
              const clone = article.cloneNode(true);
              clone.removeAttribute(attribute);
              if (emptyHeader) {
                const header = clone.querySelector(":scope > div:first-child > div:first-child > div:first-child");
                if (header) header.replaceChildren();
              }
              article.replaceWith(clone);
              return clone;
            };
            const state = el => ({ marked: el.hasAttribute(attribute), height: el.getBoundingClientRect().height });
            const whole = remount(suggested, false);
            await Promise.resolve();
            const wholeState = state(whole);
            const noHeader = remount(whole, true);
            await Promise.resolve();
            const noHeaderState = state(noHeader);
            const followed = remount(shown, false);
            await Promise.resolve();
            const followedState = state(followed);
            return { whole: wholeState, noHeader: noHeaderState, followed: followedState };
            """,
            contentWorld: .defaultClient
        )
        let results = try XCTUnwrap(result as? [String: Any])
        XCTAssertNil(results["error"], "\(results)")
        for name in ["whole", "noHeader"] {
            let state = try XCTUnwrap(results[name] as? [String: Any], name)
            XCTAssertEqual(state["marked"] as? Bool, true, "\(name): \(state)")
            XCTAssertLessThanOrEqual(state["height"] as? Double ?? .infinity, 3, "\(name): \(state)")
        }
        let followed = try XCTUnwrap(results["followed"] as? [String: Any])
        XCTAssertEqual(followed["marked"] as? Bool, false, "\(followed)")
        XCTAssertGreaterThan(followed["height"] as? Double ?? 0, 3, "\(followed)")
    }

    // Build 111: Home moved sideways under a finger, so something in it was wider than the screen. The
    // noSidewaysPan rule clips Instagram's main sideways (overflow-x: clip, which unlike hidden makes no
    // scroll container, so sticky bars keep working). Not on the root: there it turns into hidden on the
    // viewport, which iOS doesn't fully honor (WebKit bug 222777). Not on body's children: they hold
    // Instagram's dialogs, and Safari has been reported to clip the other axis too with overflow-x: clip.
    // With a 2000px box in the feed the page stays as wide as the window and can't be moved sideways; a
    // scroller in the story tray still scrolls, the page still scrolls down, a sticky bar still sticks, a
    // box hanging below main still shows, and the debug report names the wide box. Without the rule (an
    // inline style beats our !important) the same box widens the page. Captures have no meta tags, so
    // Instagram's viewport (the device's width) is put back; without it the page is laid out 980px wide.
    func testNoSidewaysPan() async throws {
        let filters = await FilterEngine.load()
        let (capture, baseURL) = try fixture("home-foryou-suggested.html")
        let html = capture.replacingOccurrences(
            of: "<head>",
            with: #"<head><meta name="viewport" content="width=device-width, initial-scale=1">"#
        )
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }

        let result = try await page.webView.callAsyncJavaScript(
            """
            const tray = document.querySelector('[data-pagelet="story_tray"]');
            const main = document.querySelector("main");
            if (!tray || !main) return { error: "fixture changed: tray " + !!tray + ", main " + !!main };
            const add = (parent, css, first) => {
              const element = document.createElement("div");
              element.style.cssText = css;
              first ? parent.prepend(element) : parent.append(element);
              return element;
            };
            const sticky = add(main, "position: sticky; top: 0; height: 10px;", true);
            add(main, "width: 2000px; height: 50px;");
            add(main, "height: 3000px;");
            // Hangs 100px below main, like a menu would.
            const hanger = add(add(main, "position: relative; height: 0;"), "position: absolute; top: 0; left: 0; width: 100px; height: 100px;");
            const scroller = add(tray, "overflow-x: auto; width: 100%;");
            add(scroller, "width: 2000px; height: 20px;");
            // The page's scrolling is the native scroll view's (WebKit on iOS): right after scrollTo the page
            // reads the asked-for position, and the clamped one and sticky boxes only once the view reports back.
            const settle = () => new Promise(r => setTimeout(r, 300));
            const sideways = async () => {
              window.scrollTo(500, 0);
              await settle();
              const x = window.scrollX;
              window.scrollTo(0, 0);
              await settle();
              return x;
            };
            await settle();

            const pageWidth = document.documentElement.scrollWidth;
            const scrollX = await sideways();
            scroller.scrollLeft = 300;
            await settle();
            const trayScroll = scroller.scrollLeft;
            // Past the sticky bar's own place (main starts low in an unstyled capture).
            const scrollTarget = Math.round(sticky.getBoundingClientRect().top + window.scrollY) + 600;
            window.scrollTo(0, scrollTarget);
            await settle();
            const scrollY = window.scrollY;
            const stickyTop = sticky.getBoundingClientRect().top;
            window.scrollTo(0, window.scrollY + hanger.getBoundingClientRect().top - 200);
            await settle();
            const hangerTop = hanger.getBoundingClientRect().top;
            const hangerShows = document.elementFromPoint(50, hangerTop + 80) === hanger;
            window.scrollTo(0, 0);
            await settle();
            const report = window.__unreelOverflowReport();

            main.style.setProperty("overflow-x", "visible", "important");
            await settle();
            const unclippedWidth = document.documentElement.scrollWidth;
            const unclippedScrollX = await sideways();
            return {
              window: window.innerWidth, pageWidth: pageWidth, scrollX: scrollX, trayScroll: trayScroll,
              scrollTarget: scrollTarget, scrollY: scrollY,
              stickyTop: stickyTop, hangerTop: hangerTop, hangerShows: hangerShows, report: report,
              unclippedWidth: unclippedWidth, unclippedScrollX: unclippedScrollX
            };
            """,
            contentWorld: .defaultClient
        )
        let results = try XCTUnwrap(result as? [String: Any])
        XCTAssertNil(results["error"], "\(results)")
        let window = try XCTUnwrap(results["window"] as? Double)
        XCTAssertEqual(window, 390, "\(results)")
        XCTAssertLessThanOrEqual(results["pageWidth"] as? Double ?? .infinity, window, "\(results)")
        XCTAssertEqual(results["scrollX"] as? Double, 0, "\(results)")
        XCTAssertEqual(results["trayScroll"] as? Double, 300, "\(results)")
        let scrollTarget = try XCTUnwrap(results["scrollTarget"] as? Double)
        XCTAssertEqual(results["scrollY"] as? Double, scrollTarget, "\(results)")
        XCTAssertEqual(results["stickyTop"] as? Double ?? .infinity, 0, accuracy: 1, "\(results)")
        XCTAssertEqual(results["hangerShows"] as? Bool, true, "\(results)")
        let report = try XCTUnwrap(results["report"] as? String)
        XCTAssertTrue(report.contains("div, 2000 wide at "), report)
        XCTAssertGreaterThan(results["unclippedWidth"] as? Double ?? 0, window, "\(results)")
        XCTAssertGreaterThan(results["unclippedScrollX"] as? Double ?? 0, 0, "\(results)")
    }

    // Exactly one "Your story" item in Home's tray (owner, 2026-11-14: both showed with an active story).
    // Instagram's own item with the upload form (no active story): ours steps aside. With an active story
    // Instagram's first item is a plain one like a friend's (owner's capture): while its picture is
    // someone else's, ours stays first; once its picture is your avatar's file (other host, size and
    // signature), ours steps aside and Instagram's gets our "+", which adds a story (the story photo
    // picker: Instagram's upload input in the header) without Instagram seeing the tap; a tap on the
    // picture is Instagram's. When another item has the same picture file (Instagram's default picture,
    // the same for everyone without one), the first may be a friend's: ours comes back and the overlay
    // goes. The debug sheet's line says which item it is. Captures have no picture sources, so the test
    // sets them, as Instagram does late.
    func testYourStoryItem() async throws {
        let filters = await FilterEngine.load()
        let (html, baseURL) = try fixture("home-foryou-suggested.html")
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }

        let result = try await page.webView.callAsyncJavaScript(
            """
            const settle = () => new Promise(r => setTimeout(r, 500));
            const tray = document.querySelector('[data-pagelet="story_tray"]');
            const avatar = document.querySelector('[data-unreel-nav] a[href="/me/"] img');
            const upload = document.querySelector('header input[type="file"][accept="image/jpeg"]');
            const withForm = tray && tray.querySelector('[role="button"]:has(> form[role="presentation"])');
            if (!withForm || !avatar || !upload) return { error: "fixture changed: form " + !!withForm + ", avatar " + !!avatar + ", upload " + !!upload };
            const overlay = '[data-unreel-your-story-plus="overlay"]';
            const state = () => ({
              ours: tray.querySelectorAll("[data-unreel-your-story]").length,
              oursFirst: tray.querySelector("[data-unreel-your-story]:first-child") !== null,
              overlays: tray.querySelectorAll(overlay).length,
              line: window.__unreelFilterReport().split("\\n")[1]
            });

            const form = state();

            avatar.setAttribute("src", "https://cdn.example.invalid/v/t51.2885-19/111_n.jpg?stp=dst-jpg_s150x150&oh=a");
            withForm.remove();
            const first = tray.querySelector('[role="button"]:not([data-unreel-your-story])');
            const picture = first.querySelector("img");
            picture.setAttribute("src", "https://cdn.example.invalid/v/t51.2885-19/222_n.jpg?stp=dst-jpg_s320x320&oh=b");
            await settle();
            const differs = state();

            picture.setAttribute("src", "https://scontent.example.invalid/v/t51.2885-19/111_n.jpg?stp=dst-jpg_s320x320&oh=c");
            await settle();
            const image = state();
            const plus = first.querySelector(overlay);
            if (!plus) return { form: form, differs: differs, image: image, error: "no overlay on Instagram's item" };

            let opened = null;
            upload.addEventListener("click", e => { opened = "picker"; e.preventDefault(); });
            let seen = [];
            for (const type of ["pointerdown", "click"]) {
              document.addEventListener(type, e => { if (first.contains(e.target)) seen.push(type); }, true);
            }
            const tap = target => {
              target.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
              target.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true }));
            };
            tap(plus);
            const plusTap = { opened: opened, seen: seen.join(",") };
            seen = [];
            tap(picture);
            const pictureSeen = seen.join(",");

            const second = tray.querySelectorAll('[role="button"]:not([data-unreel-your-story])')[1];
            if (!second) return { error: "fixture changed: one item in the tray" };
            second.querySelector("img").setAttribute("src", "https://cdn.example.invalid/v/t51.2885-19/111_n.jpg?stp=dst-jpg_s150x150&oh=d");
            await settle();
            const ambiguous = state();
            return { form: form, differs: differs, image: image, plusTap: plusTap, pictureSeen: pictureSeen, ambiguous: ambiguous };
            """,
            contentWorld: .defaultClient
        )
        let results = try XCTUnwrap(result as? [String: Any])
        XCTAssertNil(results["error"], "\(results)")
        let form = try XCTUnwrap(results["form"] as? [String: Any])
        XCTAssertEqual(form["ours"] as? Int, 0, "\(form)")
        XCTAssertEqual(form["overlays"] as? Int, 0, "\(form)")
        XCTAssertEqual(form["line"] as? String, "your story: Instagram's (form)", "\(form)")
        let differs = try XCTUnwrap(results["differs"] as? [String: Any])
        XCTAssertEqual(differs["ours"] as? Int, 1, "\(differs)")
        XCTAssertEqual(differs["oursFirst"] as? Bool, true, "\(differs)")
        XCTAssertEqual(differs["overlays"] as? Int, 0, "\(differs)")
        XCTAssertEqual(differs["line"] as? String, "your story: ours", "\(differs)")
        let image = try XCTUnwrap(results["image"] as? [String: Any])
        XCTAssertEqual(image["ours"] as? Int, 0, "\(image)")
        XCTAssertEqual(image["overlays"] as? Int, 1, "\(image)")
        XCTAssertEqual(image["line"] as? String, "your story: Instagram's (image)", "\(image)")
        let plusTap = try XCTUnwrap(results["plusTap"] as? [String: Any])
        XCTAssertEqual(plusTap["opened"] as? String, "picker", "\(plusTap)")
        XCTAssertEqual(plusTap["seen"] as? String, "", "Instagram saw the + tap: \(plusTap)")
        XCTAssertEqual(results["pictureSeen"] as? String, "pointerdown,click", "\(results)")
        let ambiguous = try XCTUnwrap(results["ambiguous"] as? [String: Any])
        XCTAssertEqual(ambiguous["ours"] as? Int, 1, "\(ambiguous)")
        XCTAssertEqual(ambiguous["oursFirst"] as? Bool, true, "\(ambiguous)")
        XCTAssertEqual(ambiguous["overlays"] as? Int, 0, "\(ambiguous)")
        XCTAssertEqual(ambiguous["line"] as? String, "your story: ours (ambiguous avatar)", "\(ambiguous)")
    }

    // Home on launch with an active story (build 113): Instagram's tray comes before your avatar has its
    // picture, so for a moment ours showed next to Instagram's own item. Until the app's story state
    // arrives ours stays, as a plain circle (no ring around an empty picture). Once the app says
    // "active" (its cached state), Instagram's first item is taken at once: ours goes and Instagram's gets
    // our "+", and the debug line says "(cached)". When your avatar's picture arrives and it isn't that
    // item's, ours comes back with its picture and ring. Any change on the page runs the next check
    // (Home's feed always has some; here an empty div).
    func testYourStoryCachedActive() async throws {
        let filters = await FilterEngine.load()
        let (html, baseURL) = try fixture("home-foryou-suggested.html")
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }

        let result = try await page.webView.callAsyncJavaScript(
            """
            const settle = () => new Promise(r => setTimeout(r, 500));
            const tray = document.querySelector('[data-pagelet="story_tray"]');
            const avatar = document.querySelector('[data-unreel-nav] a[href="/me/"] img');
            const withForm = tray && tray.querySelector('[role="button"]:has(> form[role="presentation"])');
            if (!withForm || !avatar) return { error: "fixture changed: form " + !!withForm + ", avatar " + !!avatar };
            if (avatar.getAttribute("src")) return { error: "fixture changed: the avatar has a source" };
            const overlay = '[data-unreel-your-story-plus="overlay"]';
            const state = () => {
              const ours = tray.querySelector("[data-unreel-your-story]");
              const picture = ours && ours.querySelector("img");
              return {
                ours: tray.querySelectorAll("[data-unreel-your-story]").length,
                overlays: tray.querySelectorAll(overlay).length,
                ring: ours ? ours.firstElementChild.style.background.includes("gradient") : null,
                picture: picture ? picture.getAttribute("src") || "" : null,
                line: window.__unreelFilterReport().split("\\n")[1]
              };
            };

            withForm.remove();
            const first = tray.querySelector('[role="button"]:not([data-unreel-your-story])');
            first.querySelector("img").setAttribute("src", "https://cdn.example.invalid/v/t51.2885-19/111_n.jpg?stp=dst-jpg_s320x320&oh=b");
            await settle();
            const unknown = state();

            window.__unreelSetOwnStory(true);
            const ringBeforePicture = state().ring;
            await settle();
            const cached = state();
            const overlayOnFirst = first.querySelector(overlay) !== null;

            avatar.setAttribute("src", "https://cdn.example.invalid/v/t51.2885-19/999_n.jpg?stp=dst-jpg_s150x150&oh=a");
            document.body.appendChild(document.createElement("div"));
            await settle();
            const differs = state();
            return { unknown: unknown, ringBeforePicture: ringBeforePicture, cached: cached, overlayOnFirst: overlayOnFirst, differs: differs };
            """,
            contentWorld: .defaultClient
        )
        let results = try XCTUnwrap(result as? [String: Any])
        XCTAssertNil(results["error"], "\(results)")
        let unknown = try XCTUnwrap(results["unknown"] as? [String: Any])
        XCTAssertEqual(unknown["ours"] as? Int, 1, "\(unknown)")
        XCTAssertEqual(unknown["picture"] as? String, "", "\(unknown)")
        XCTAssertEqual(unknown["ring"] as? Bool, false, "\(unknown)")
        XCTAssertEqual(unknown["line"] as? String, "your story: ours", "\(unknown)")
        XCTAssertEqual(results["ringBeforePicture"] as? Bool, false, "no ring around an empty picture: \(results)")
        let cached = try XCTUnwrap(results["cached"] as? [String: Any])
        XCTAssertEqual(cached["ours"] as? Int, 0, "\(cached)")
        XCTAssertEqual(cached["overlays"] as? Int, 1, "\(cached)")
        XCTAssertEqual(cached["line"] as? String, "your story: Instagram's (cached)", "\(cached)")
        XCTAssertEqual(results["overlayOnFirst"] as? Bool, true, "\(results)")
        let differs = try XCTUnwrap(results["differs"] as? [String: Any])
        XCTAssertEqual(differs["ours"] as? Int, 1, "\(differs)")
        XCTAssertEqual(differs["overlays"] as? Int, 0, "\(differs)")
        XCTAssertEqual(differs["ring"] as? Bool, true, "\(differs)")
        XCTAssertEqual(differs["picture"] as? String, "https://cdn.example.invalid/v/t51.2885-19/999_n.jpg?stp=dst-jpg_s150x150&oh=a", "\(differs)")
        XCTAssertEqual(differs["line"] as? String, "your story: ours", "\(differs)")
    }

    // Owner, 2026-11-14: the login page shows only what logging in needs. Its "get the app" section, the store
    // badges and an "Open Instagram" link go, by href and structure (the block with store links and no
    // field or /accounts/ link), never by text; the form, Log in, Forgot password, Sign up and Instagram's own
    // error message stay. Still none of our script there.
    func testLoginPageAppLinksHidden() async throws {
        let filters = await FilterEngine.load()
        let html = """
            <!doctype html><html><head><title>x</title></head><body><main>            <div id="open"><a href="https://applink.instagram.com/?pending_link=x&amp;fall_back_to_web=false">x</a></div>            <div id="form"><form><input name="username"><input name="password" type="password">            <button id="login" type="submit">x</button></form><div id="error" role="alert">x</div>            <a id="forgot" href="/accounts/password/reset/">x</a></div>            <div id="signup"><span>x</span><a href="/accounts/emailsignup/">x</a></div>            <div id="getApp"><span>x</span><div><a href="https://apps.apple.com/app/instagram/id389801252?vt=lo"><img></a>            <a href="https://play.google.com/store/apps/details?id=com.instagram.android"><img></a></div></div>            </main></body></html>
            """
        let baseURL = try XCTUnwrap(URL(string: "https://www.instagram.com/accounts/login/?next=%2F"))
        let page = await load(html: html, baseURL: baseURL, filters: filters)
        defer { page.close() }
        let result = try await page.webView.callAsyncJavaScript(
            """
            const shown = id => document.getElementById(id).getClientRects().length > 0;
            const appLink = document.querySelector('#open a');
            return {
              getApp: shown("getApp"), openLink: appLink.getClientRects().length > 0,
              form: shown("form"), login: shown("login"), error: shown("error"), forgot: shown("forgot"), signup: shown("signup"),
              styles: document.querySelectorAll("style").length
            };
            """,
            contentWorld: .defaultClient
        )
        let state = try XCTUnwrap(result as? [String: Any])
        XCTAssertEqual(state["getApp"] as? Bool, false, "\(state)")
        XCTAssertEqual(state["openLink"] as? Bool, false, "\(state)")
        for id in ["form", "login", "error", "forgot", "signup"] {
            XCTAssertEqual(state[id] as? Bool, true, "\(id): \(state)")
        }
        XCTAssertEqual(state["styles"] as? Int, 0, "\(state)")
    }

    // The "Measure performance" switch adds measuring code to the filter script (owner, 2026-11-11): with
    // it on, every fixture is filtered the same, Hidden today records the same, and the measurements run
    // without a script error. Reels in the captures have their link from the start, so CSS collapses them
    // before their first layout: none counts as hidden after it was drawn.
    func testMeasurePerformanceKeepsFilters() async throws {
        let wasOn = DebugSwitches.measurePerformance
        DebugSwitches.measurePerformance = true
        defer { DebugSwitches.measurePerformance = wasOn }
        let filters = await FilterEngine.load()

        let fixtures = try XCTUnwrap(Bundle(for: FilterTests.self).url(forResource: "Fixtures", withExtension: nil))
        let expectations = try JSONDecoder().decode(
            [String: Expectation].self,
            from: Data(contentsOf: fixtures.appendingPathComponent("expectations.json"))
        )
        for (name, expectation) in expectations.sorted(by: { $0.key < $1.key }) {
            let (html, baseURL) = try fixture(name)
            let errors = try await check(html: html, baseURL: baseURL, expectation: expectation, filters: filters)
            XCTAssertEqual(errors, [], name)
        }

        let cases: [(name: String, hidden: [String])] = [
            ("home-following-top.html", ["reel De7gM1FNB4E", "reel De7gOzAvjwh"]),
            ("home-foryou-suggested.html", ["suggested DfUdOV3DGA0"]),
        ]
        for (name, hidden) in cases {
            let (html, baseURL) = try fixture(name)
            let page = await load(html: html, baseURL: baseURL, filters: filters)
            let result = try await page.webView.callAsyncJavaScript(
                """
                await new Promise(r => setTimeout(r, 2100));
                return { counts: window.__unreelPageCounts(), report: window.__unreelPerfReport() };
                """,
                contentWorld: .defaultClient
            )
            page.close()
            XCTAssertEqual(page.recorder.feedHidden.sorted(), hidden, name)
            let results = try XCTUnwrap(result as? [String: Any], name)
            let counts = try XCTUnwrap(results["counts"] as? String, name)
            let report = try XCTUnwrap(results["report"] as? String, name)
            XCTAssertTrue(counts.contains("hidden after drawn"), counts)
            XCTAssertTrue(counts.contains("reels 0,"), counts)
            XCTAssertTrue(counts.contains("blank posts"), counts)
            XCTAssertTrue(report.contains("other costs"), report)
        }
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

    // Stories off: a tap on an avatar with a story ring opens the person's profile (a feed post: the
    // link on their name) or does nothing (on the profile), and Instagram's own listeners (on its root,
    // both phases) never see it, so it never opens the story. Stories on: Instagram gets the tap.
    func testStoryAvatarTap() async throws {
        let storiesOff = await FilterEngine.load(togglesOn: [])
        let storiesOn = await FilterEngine.load()
        let cases: [(name: String, filters: FilterEngine, opened: String?, instagramSees: Bool)] = [
            ("home-following-top.html", storiesOff, "/user/", false),
            ("profile.html", storiesOff, nil, false),
            ("home-following-top.html", storiesOn, nil, true),
        ]
        for (name, filters, opened, instagramSees) in cases {
            let (html, baseURL) = try fixture(name)
            let page = await load(html: html, baseURL: baseURL, filters: filters)
            let result = try await page.webView.callAsyncJavaScript(
                """
                // A post that isn't a Reel (Reels are collapsed whole), or the profile picture.
                const post = 'article:not(:has(a[href*="/reel/"], a[href^="/reels/audio/"]))';
                const avatar = document.querySelector(post + ' [role="button"]:has(> canvas), main header [role="button"]:has(> canvas)');
                if (!avatar) return { error: "no avatar" };
                let opened = null;
                let instagramSees = false;
                for (const link of document.querySelectorAll('a[href^="/"]')) {
                  link.addEventListener("click", function (event) { opened = link.getAttribute("href"); event.preventDefault(); });
                }
                for (const type of ["pointerdown", "click"]) {
                  document.addEventListener(type, function (event) { if (avatar.contains(event.target)) instagramSees = true; }, true);
                }
                const target = avatar.querySelector("img") || avatar;
                target.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true }));
                target.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true }));
                return { opened: opened, instagramSees: instagramSees };
                """,
                contentWorld: .page
            )
            page.close()
            let results = try XCTUnwrap(result as? [String: Any], name)
            XCTAssertNil(results["error"], name)
            XCTAssertEqual(results["opened"] as? String, opened, name)
            XCTAssertEqual(results["instagramSees"] as? Bool, instagramSees, name)
        }
    }

    // A capture and its page's URL (in its first comment). Captures are taken with the filters on;
    // our own marks are dropped so the test starts clean.
    private func fixture(_ name: String) throws -> (html: String, baseURL: URL) {
        let fixtures = try XCTUnwrap(Bundle(for: FilterTests.self).url(forResource: "Fixtures", withExtension: nil))
        let html = try String(contentsOf: fixtures.appendingPathComponent(name), encoding: .utf8)
            .replacingOccurrences(of: #" data-unreel-hidden="[^"]*""#, with: "", options: .regularExpression)
        let pathRange = try XCTUnwrap(html.range(of: #"(?<=<!-- )\S+(?= -->)"#, options: .regularExpression), name)
        let baseURL = try XCTUnwrap(URL(string: "https://www.instagram.com" + html[pathRange]))
        return (html, baseURL)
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
