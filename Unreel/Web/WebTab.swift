import Observation
import UIKit
import WebKit

// One long-lived WKWebView for a native tab.
@MainActor
@Observable
final class WebTab: NSObject {
    private static let pageDidDrawMessageName = "pageDidDraw"
    private static let navMessageName = "unreelNav"
    private static let instagramURL = URL(string: "https://www.instagram.com/")!
    private static let pageDidDrawScript = """
    (function() {
      const notify = function() {
        if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.\(pageDidDrawMessageName)) {
          window.webkit.messageHandlers.\(pageDidDrawMessageName).postMessage("");
        }
      };
      const scheduleNotify = function() {
        requestAnimationFrame(function() {
          requestAnimationFrame(notify);
        });
      };

      if (document.readyState === "interactive" || document.readyState === "complete") {
        scheduleNotify();
      } else {
        window.addEventListener("DOMContentLoaded", scheduleNotify, { once: true });
      }
    })();
    """

    // Debug tool (until Phase 7): who moves the page's scroll position (Home's feed jumps ~620 px up
    // right after Instagram unmounts posts, builds 50–51). Runs in the page's own world, where
    // Instagram's code calls these, and wraps every API that can move the page: window.scrollTo,
    // scroll and scrollBy, the same and the scrollTop setter on the page's scrolling element (html or
    // body), and scrollIntoView(IfNeeded) and focus() on any element (both scroll it into view).
    // Calls on inner scrollers (e.g. the story tray) can't move the page and aren't reported. Each
    // call goes to the filter script (isolated world, the only one that can reach the app) as an
    // "unreel-scroll-call" event on document, at most 30 per page, with the scroll position before
    // and after, the first 3 stack frames of the caller and whether a dialog is open; a last line says
    // when the 30 are used up (until then, no call before a jump means there was none). Also, for
    // Instagram's scroll reset with no URL change (build 67, 14:23:10): where focus goes, and the
    // page's own history changes ("unreel-history", at most 30 per page): pushState, replaceState when
    // it changes the URL, popstate.
    private static let scrollProbeScript = #"""
    (function() {
      let budget = 30;
      let historyBudget = 30;
      const isPage = function(element) {
        return element === document.scrollingElement || element === document.documentElement || element === document.body;
      };
      const describe = function(element) {
        const role = element.getAttribute("role");
        return element.tagName.toLowerCase() + (role ? "[role=" + role + "]" : "");
      };
      const focusTarget = function(element) {
        const tabIndex = element.getAttribute("tabindex");
        return describe(element) + (tabIndex !== null ? "[tabindex=" + tabIndex + "]" : "") +
          (element.closest('[role="dialog"]') ? " in a dialog" : "");
      };
      // The caller's first 3 frames after `skip` of the probe's own (this function included); each as
      // function@…last 20 characters of the script URL:line:column (Instagram's file names are long
      // hashes).
      const frames = function(skip) {
        return (new Error().stack || "").split("\n").slice(skip, skip + 3).map(function(frame) {
          const match = /^(.*?)@(.*):(\d+):(\d+)$/.exec(frame);
          return match ? (match[1] || "(anonymous)") + "@…" + match[2].slice(-20) + ":" + match[3] + ":" + match[4] : frame;
        }).join(" < ");
      };
      // Calls `original`; reported while the budget lasts unless `api` is null.
      const call = function(original, self, args, api) {
        if (budget <= 0 || !api) {
          return original.apply(self, args);
        }
        const before = window.scrollY;
        const result = original.apply(self, args);
        budget -= 1;
        const value = Array.prototype.map.call(args, function(arg) {
          return typeof arg === "object" && arg !== null ? JSON.stringify(arg) : String(arg);
        }).join(", ");
        document.dispatchEvent(new CustomEvent("unreel-scroll-call", { detail:
          api + " " + (value || "()") + " at y " + Math.round(before) + " → " + Math.round(window.scrollY) + " | " + frames(3) +
          (document.querySelector('[role="dialog"]') ? " | dialog open" : "")
        }));
        if (budget === 0) {
          document.dispatchEvent(new CustomEvent("unreel-scroll-call", { detail: "(30 reported: later calls on this page aren't)" }));
        }
        return result;
      };

      const page = function() {
        return location.pathname + location.search;
      };
      const reportHistory = function(text) {
        if (historyBudget > 0) {
          historyBudget -= 1;
          document.dispatchEvent(new CustomEvent("unreel-history", { detail: text + " at y " + Math.round(window.scrollY) }));
        }
      };
      for (const name of ["pushState", "replaceState"]) {
        const original = History.prototype[name];
        History.prototype[name] = function() {
          const from = page();
          const result = original.apply(this, arguments);
          const to = page();
          if (name === "pushState" || to !== from) {
            reportHistory("history." + name + " " + from + " → " + to + (to === from ? " (same URL)" : "") + " | " + frames(2));
          }
          return result;
        };
      }
      window.addEventListener("popstate", function() {
        reportHistory("popstate → " + page());
      });

      for (const name of ["scrollTo", "scroll", "scrollBy"]) {
        const onWindow = window[name];
        window[name] = function() {
          return call(onWindow, this, arguments, "window." + name);
        };
        const onElement = Element.prototype[name];
        Element.prototype[name] = function() {
          return call(onElement, this, arguments, isPage(this) ? describe(this) + "." + name : null);
        };
      }
      for (const name of ["scrollIntoView", "scrollIntoViewIfNeeded"]) {
        const original = Element.prototype[name];
        if (original) {
          Element.prototype[name] = function() {
            return call(original, this, arguments, describe(this) + "." + name);
          };
        }
      }
      const focus = HTMLElement.prototype.focus;
      HTMLElement.prototype.focus = function(options) {
        return call(focus, this, arguments, options && options.preventScroll ? null : focusTarget(this) + ".focus");
      };
      const scrollTop = Object.getOwnPropertyDescriptor(Element.prototype, "scrollTop");
      Object.defineProperty(Element.prototype, "scrollTop", {
        configurable: true,
        enumerable: scrollTop.enumerable,
        get: scrollTop.get,
        set: function(value) {
          call(scrollTop.set, this, [value], isPage(this) ? describe(this) + ".scrollTop =" : null);
        }
      });
    })();
    """#

    // Hides Instagram's bottom nav, reads the username from it and sends links that belong
    // to another native tab to the app. Matches by href and structure only, never by text.
    private static func navScript(tab: BrowserStore.Tab, username: String?) -> String {
        let usernameLiteral = username.map { "\"\($0)\"" } ?? "null"
        return #"""
        (function() {
          const tab = "\#(tab.rawValue)";
          let username = \#(usernameLiteral);
          const post = function(body) {
            const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.\#(navMessageName);
            if (handler) {
              handler.postMessage(body);
            }
          };

          // Instagram's own "Use the app" banner dismissal, set before the page reads it.
          try {
            localStorage.setItem("ig_uta_b", String(Date.now()));
          } catch (error) {}

          const style = document.createElement("style");
          style.textContent = "[data-unreel-nav] { display: none !important; }";
          document.documentElement.appendChild(style);

          // The bottom nav is the fixed element holding both the Explore and a Reels link.
          let nav = null;
          const findNav = function() {
            if (nav && nav.isConnected) {
              return;
            }
            nav = null;
            for (const link of document.querySelectorAll('a[href="/explore/"]')) {
              let node = link.parentElement;
              while (node && node !== document.body && getComputedStyle(node).position !== "fixed") {
                node = node.parentElement;
              }
              if (node && node !== document.body && node.querySelector('a[href^="/reels/"]')) {
                nav = node;
                break;
              }
            }
            if (!nav) {
              return;
            }
            nav.setAttribute("data-unreel-nav", "");

            // The profile link is the nav's only other single-segment path.
            for (const link of nav.querySelectorAll("a[href]")) {
              const path = new URL(link.href, location.href).pathname;
              if (/^\/[A-Za-z0-9._]+\/$/.test(path) && path !== "/explore/" && path !== "/reels/") {
                const name = path.slice(1, -1);
                if (name !== username) {
                  username = name;
                  post({ type: "username", value: name });
                }
                break;
              }
            }
          };

          // Debug measurement (until Phase 7): time spent here, for the performance report and the
          // filter script's 5 s URL log summary (same content world).
          const navPerf = { batches: 0, ms: 0 };
          window.__unreelNavPerfData = navPerf;
          window.__unreelNavPerf = function() {
            return "nav script: " + navPerf.batches + " batches, " + Math.round(navPerf.ms * 10) / 10 + " ms total";
          };

          // Like the filter observer: at most every 125 ms, never while this tab is hidden; while
          // Instagram's nav is missing (chats, stories) it is searched at most once a second.
          let scheduled = false;
          let lastRun = -Infinity;
          let lastSearch = -Infinity;
          const run = function() {
            scheduled = false;
            lastRun = performance.now();
            if (!(nav && nav.isConnected) && lastRun - lastSearch < 1000) {
              return;
            }
            lastSearch = lastRun;
            findNav();
            navPerf.batches += 1;
            navPerf.ms += performance.now() - lastRun;
          };
          const schedule = function() {
            if (scheduled || document.visibilityState === "hidden") {
              return;
            }
            scheduled = true;
            setTimeout(function() {
              requestAnimationFrame(run);
            }, Math.max(0, 125 - (performance.now() - lastRun)));
          };
          document.addEventListener("visibilitychange", schedule);
          new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true });

          const ownerOf = function(path) {
            if (path === "/") {
              return "home";
            }
            if (path.startsWith("/direct/")) {
              return "messages";
            }
            if (username && (path === "/" + username + "/" || path === "/" + username)) {
              return "profile";
            }
            return null;
          };

          window.addEventListener("click", function(event) {
            const link = event.target instanceof Element ? event.target.closest("a[href]") : null;
            if (!link) {
              return;
            }
            const url = new URL(link.href, location.href);
            if (url.origin !== location.origin) {
              return;
            }
            const owner = ownerOf(url.pathname);
            if (!owner || owner === tab) {
              return;
            }
            event.preventDefault();
            event.stopImmediatePropagation();
            post({ type: "openTab", tab: owner, path: url.pathname + url.search });
          }, true);
        })();
        """#
    }

    let tab: BrowserStore.Tab
    let webView: WKWebView
    private(set) var isPageVisible = false
    // When the page first drew, and whether it has shown real content since (the filter script's
    // "contentReady": a loaded image at least 100 px wide, outside hidden posts; on Home, the first post's
    // image). The other tabs' preloads wait for Home's (owner, 2026-11-11).
    @ObservationIgnored private(set) var firstDrawAt: Date?
    @ObservationIgnored private(set) var hasShownContent = false
    // An Instagram sheet or menu ([role="dialog"]) is open; the tab bar hides so it doesn't cover it.
    private(set) var isDialogOpen = false
    // Instagram's cookie consent is on this page (see FilterScript.js reportDialog).
    @ObservationIgnored private(set) var isCookieDialogOpen = false
    private(set) var path: String

    @ObservationIgnored private unowned let store: BrowserStore
    @ObservationIgnored private var filters: FilterEngine
    @ObservationIgnored private let refreshControl = UIRefreshControl()
    @ObservationIgnored private var urlObservation: NSKeyValueObservation?
    // Debug tool (until Phase 7): content inset changes in the URL log (see logNativeScroll).
    @ObservationIgnored private var insetObservation: NSKeyValueObservation?
    // Debug tool (until Phase 7): the scroll view's own jumps, at most 100 per page (see logNativeJump).
    @ObservationIgnored private var offsetObservation: NSKeyValueObservation?
    @ObservationIgnored private var lastOffsetY: CGFloat = 0
    @ObservationIgnored private var nativeJumpBudget = 100
    @ObservationIgnored private var leftPath: String?
    @ObservationIgnored private var lastFeedCorrection: Date?
    @ObservationIgnored private var feedCorrectionScheduled = false
    @ObservationIgnored private var pendingOwnStory: ((String) -> Void)?
    @ObservationIgnored private var refreshCover: UIView?
    @ObservationIgnored private var pendingNavigationReason: String?
    @ObservationIgnored private var needsReloadAfterTermination = false
    // The page's path while it's replaced by about:blank to free memory; reopening goes back to it.
    @ObservationIgnored private(set) var unloadedPath: String?
    // Debug tool (until Phase 7): the last page counts, logged again when iOS kills the page.
    @ObservationIgnored private var lastPageCounts: (text: String, at: Date)?
    // Debug tool (until Phase 7): the running "Test reel link" run (see testReelLinks).
    @ObservationIgnored private var reelLinkTest: (id: Int, from: URL, left: Bool, done: CheckedContinuation<Bool, Never>)?
    @ObservationIgnored private var reelLinkTestCount = 0
    // Debug tool (until Phase 7): every URL change and navigation decision, newest last.
    @ObservationIgnored private(set) var urlLog: [String] = []
    // The Instagram URL protection's web filter (on while Unreel isn't in the foreground) kept this
    // tab from (WebKitErrorDomain 105, then WebKit's ContentFilterBlockedPage, build 60), loaded again
    // once Unreel has turned the filter off; and the loads since then.
    @ObservationIgnored private var filterBlockedURL: URL?
    // D8: the page didn't load for lack of a connection; the browser shows OfflineNotice over it until a
    // page loads (or "Try again" loads the one that failed).
    private(set) var isOffline = false
    @ObservationIgnored private var offlineURL: URL?
    private static let offlineErrorCodes: Set<Int> = [
        NSURLErrorNotConnectedToInternet, NSURLErrorTimedOut, NSURLErrorNetworkConnectionLost,
        NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed,
        NSURLErrorInternationalRoamingOff, NSURLErrorDataNotAllowed,
    ]
    @ObservationIgnored private var filterReloads = 0
    // A captcha's window opened from a login page (see presentLoginWindow).
    @ObservationIgnored private var loginWindow: UIViewController?

    init(tab: BrowserStore.Tab, path: String, store: BrowserStore, filters: FilterEngine, reason: String) {
        self.tab = tab
        self.path = path
        self.store = store
        self.filters = filters

        // Every tab gets the same filters and scripts; the nav script also carries the tab it runs in.
        let contentController = WKUserContentController()
        if let ruleList = filters.ruleList {
            contentController.add(ruleList)
        }
        Self.addUserScripts(to: contentController, filters: filters, tab: tab, username: store.username)

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController = contentController
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.allowsInlineMediaPlayback = true
        // Like Safari: muted video may start without a tap (e.g. your story opened from Home), sound
        // still needs one. WebKit's iOS default (.all) left that story black.
        configuration.mediaTypesRequiringUserActionForPlayback = .audio
        // Appended to WebKit's default user agent, which already carries the real iOS version.
        let iOSMajorVersion = UIDevice.current.systemVersion.split(separator: ".").first ?? "17"
        configuration.applicationNameForUserAgent = "Version/\(iOSMajorVersion).0 Mobile/15E148 Safari/604.1"

        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        contentController.add(self, contentWorld: .defaultClient, name: Self.pageDidDrawMessageName)
        contentController.add(self, contentWorld: .defaultClient, name: Self.navMessageName)
        contentController.add(self, contentWorld: .defaultClient, name: FilterEngine.messageName)

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        refreshControl.addTarget(self, action: #selector(handlePullToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        insetObservation = webView.scrollView.observe(\.contentInset, options: [.old, .new]) { [weak self] _, change in
            MainActor.assumeIsolated {
                guard let self, let old = change.oldValue, let new = change.newValue, old != new else { return }
                self.logNativeScroll("content inset top \(Int(old.top)) → \(Int(new.top)), bottom \(Int(old.bottom)) → \(Int(new.bottom))")
            }
        }
        offsetObservation = webView.scrollView.observe(\.contentOffset, options: [.new]) { [weak self] scrollView, _ in
            MainActor.assumeIsolated {
                self?.logNativeJump(scrollView)
            }
        }

        // Instagram navigates in-page with pushState, which the navigation delegate doesn't see,
        // so blocked routes reached that way are left here.
        urlObservation = webView.observe(\.url, options: [.new]) { [weak self] webView, _ in
            MainActor.assumeIsolated {
                guard let self, let url = webView.url else { return }
                self.log("url", url)
                if let test = self.reelLinkTest {
                    if url != test.from {
                        self.reelLinkTest?.left = true
                    } else if test.left {
                        self.endReelLinkTest(back: true)
                    }
                }
                let previousPath = self.path
                self.path = url.path(percentEncoded: true)
                // Our scripts stop at their first line on a login page, so a move into or out of one without
                // a load (Instagram's own in-page navigation) loads the page again: a login page without
                // anything of ours left from the page before, the page after it with our scripts.
                if FilterEngine.isAuthPath(previousPath) != FilterEngine.isAuthPath(self.path), self.isInstagram(url: url),
                   !webView.isLoading {
                    self.reload(reason: FilterEngine.isAuthPath(self.path) ? "entered a login page without a load" : "left a login page without a load")
                    return
                }
                if previousPath.hasPrefix("/create/"), !self.path.hasPrefix("/create/") {
                    self.store.setOwnStoryUnknown()
                }
                if self.path != self.leftPath {
                    self.leftPath = nil
                }
                // Only an arrival at "/" from another page (e.g. after login) is corrected, never a query
                // change on "/": Instagram's story editor changes the URL on "/" and a reload killed it.
                // The ways into "For you" (feed picker, the "<" in the Following header) are locked
                // structurally in filters.json instead.
                if previousPath != "/", self.isForYouFeed(url) {
                    self.returnToFollowing(url)
                }
                if previousPath.hasPrefix("/stories/"), !self.path.hasPrefix("/stories/") {
                    self.store.didLeaveStories(in: self.tab)
                }
                if self.isInstagram(url: url), previousPath == "/explore/search/", self.path == "/explore/" {
                    self.cancelSearch()
                } else if self.isInstagram(url: url), self.filters.blocksRoute(self.path) {
                    self.leaveBlockedRoute()
                } else if self.isInstagram(url: url), let owner = self.store.owner(ofPath: self.path), owner != self.tab {
                    // An in-page navigation left this tab's section (e.g. Messages → "/"): this tab goes
                    // back and the owning tab shows it.
                    self.log("route to \(owner.rawValue)", url)
                    let path = self.path
                    self.leaveBlockedRoute()
                    self.store.open(owner, path: path)
                }
            }
        }

        load(path: path, reason: reason)
    }

    // Every load we start carries a reason for the URL log; loads Instagram or WebKit start are
    // logged with their navigation type instead.
    func load(path: String, reason: String) {
        // A page freed for memory (or a killed one) isn't waiting to come back any more, e.g. Home
        // whose feed changed while it was hidden under Unreel's screen.
        unloadedPath = nil
        needsReloadAfterTermination = false
        pendingNavigationReason = reason
        guard let url = URL(string: path, relativeTo: Self.instagramURL) else { return }
        webView.load(URLRequest(url: url.absoluteURL))
    }

    // A re-tap of this tab away from its own page: back to that page's entry in history (the feed keeps
    // its place and posts), or a load of it when there's none.
    func goToRoot(_ rootPath: String, isRoot: (String) -> Bool) {
        if let item = webView.backForwardList.backList.last(where: { isInstagram(url: $0.url) && isRoot($0.url.path(percentEncoded: true)) }) {
            log("tab re-tap: back to the tab's page in history", item.url)
            webView.go(to: item)
        } else {
            load(path: rootPath, reason: "tab re-tap: the tab's page")
        }
    }

    func scrollToTop() {
        let scrollView = webView.scrollView
        logNativeScroll("to the top (tab tapped again)")
        scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: true)
    }

    // Debug tool (until Phase 7): every change of the scroll view's position or insets made outside
    // the page (ours, or UIKit's for the inset), so a scroll jump in the feed can be told apart from
    // Instagram's scroll calls ("scroll call" lines) and WebKit's own.
    private func logNativeScroll(_ change: String) {
        log("native scroll: \(change) at y \(Int(webView.scrollView.contentOffset.y))", webView.url)
    }

    // Debug tool (until Phase 7): feed jumps with no scroll call and no change of the page's height
    // (build 67: three times to exactly y 25515 while a fling went on, and from y 44456 to 0 right
    // after a return to the app). The scroll view's own jumps (more than half a screen between two
    // offset updates, no finger down), to compare with the page's "scroll jump" lines by time: the
    // side that moves first started it.
    private func logNativeJump(_ scrollView: UIScrollView) {
        let y = scrollView.contentOffset.y
        let previous = lastOffsetY
        lastOffsetY = y
        guard abs(y - previous) > scrollView.bounds.height / 2, !scrollView.isTracking, nativeJumpBudget > 0 else { return }
        nativeJumpBudget -= 1
        log("native scroll jump \(Int(y - previous))px at y \(Int(previous)) | \(nativeScrollState())", webView.url)
    }

    // Debug tool (until Phase 7): the scroll view as UIKit sees it.
    private func nativeScrollState() -> String {
        let scrollView = webView.scrollView
        let motion = scrollView.isTracking ? "finger down" : (scrollView.isDecelerating ? "decelerating" : "still")
        return "native y \(Int(scrollView.contentOffset.y)), \(motion), content height \(Int(scrollView.contentSize.height)), "
            + "view height \(Int(scrollView.bounds.height))"
    }

    // Debug tool (until Phase 7): the overflow lines first, then how many elements each rule matches.
    func filterReport() async -> String {
        let overflow = try? await webView.callAsyncJavaScript("return window.__unreelOverflowReport()", contentWorld: .defaultClient)
        let result = try? await webView.callAsyncJavaScript("return window.__unreelFilterReport()", contentWorld: .defaultClient)
        let scrollView = webView.scrollView
        let native = "scroll view: content \(Int(scrollView.contentSize.width)) wide, view \(Int(scrollView.bounds.width)), "
            + "x \(Int(scrollView.contentOffset.x))"
        return [overflow as? String ?? "overflow: no report", native, "", result as? String ?? ""].joined(separator: "\n")
    }

    // Debug tool (until Phase 7).
    func performanceReport() async -> String {
        let filter = try? await webView.callAsyncJavaScript("return window.__unreelPerfReport()", contentWorld: .defaultClient)
        let nav = try? await webView.callAsyncJavaScript("return window.__unreelNavPerf()", contentWorld: .defaultClient)
        return [
            "tab \(tab.rawValue); \(DebugSwitches.summary)",
            filter as? String ?? "no filter report",
            nav as? String ?? "no nav report",
            "",
            "URL log:",
        ].joined(separator: "\n") + "\n" + urlLog.joined(separator: "\n")
    }

    // Debug tool (until Phase 7).
    func capturePage() async -> String? {
        let result = try? await webView.callAsyncJavaScript("return window.__unreelCapture()", contentWorld: .defaultClient)
        return result as? String
    }

    private func log(_ event: String, _ url: URL?, at date: Date = .now) {
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().second().secondFraction(.fractional(3)))
        let line = "\(time) \(event) \(url?.absoluteString ?? "-")"
        urlLog.append(line)
        URLLogFile.append(tab: tab.rawValue, line: line)
        if urlLog.count > 200 {
            urlLog.removeFirst(urlLog.count - 200)
        }
    }

    // Debug tool (until Phase 7): why a main-frame navigation happens.
    private func navigationReason(_ action: WKNavigationAction) -> String {
        if let reason = pendingNavigationReason {
            pendingNavigationReason = nil
            return reason
        }
        switch action.navigationType {
        case .linkActivated: return "link"
        case .backForward: return "back/forward"
        case .reload: return "reload"
        case .formSubmitted, .formResubmitted: return "form"
        default: return "page script"
        }
    }

    // Debug tool (until Phase 7): app lifecycle in every tab's URL log.
    func logEvent(_ event: String, at date: Date = .now) {
        log(event, nil, at: date)
    }

    // Debug tool (until Phase 7): what Instagram's own code sees of us. Page world, so gated.
    private func logPageEnvironment() {
        guard canRunInPageWorld else { return }
        Task {
            let result = try? await webView.callAsyncJavaScript(
                "return navigator.userAgent + ' | window.webkit visible to page: ' + (typeof window.webkit !== 'undefined')",
                contentWorld: .page
            )
            log("page sees: \(result as? String ?? "?")", webView.url)
        }
    }

    private func leaveBlockedRoute() {
        log("leave", webView.url)
        if webView.canGoBack {
            webView.goBack()
        } else if let rootPath = store.rootPath(of: tab) {
            load(path: rootPath, reason: "blocked route")
        }
    }

    // Instagram's Cancel next to the search field opens the Explore grid (blocked). Bounced back
    // alone, the search page came back as it was (Cancel looked dead, build 54): back, then the
    // filter script empties the field and closes the keyboard.
    private func cancelSearch() {
        guard webView.canGoBack else {
            leaveBlockedRoute()
            return
        }
        webView.goBack()
        Task {
            let cleared = try? await webView.callAsyncJavaScript(
                "return window.__unreelClearSearch ? await window.__unreelClearSearch() : false;",
                contentWorld: .defaultClient
            )
            log("search cancel → " + ((cleared as? Bool) == true ? "cleared" : "no search field"), webView.url)
        }
    }

    // With Home's feed on Newest first (Following), plain "/" (e.g. after closing a story, or after
    // login) is "For you", which goes back to Following. With Friends first, "/" is Home.
    private func isForYouFeed(_ url: URL) -> Bool {
        !DebugSwitches.feedCorrectionOff
            && store.homeFeed == .newestFirst
            && tab == .home
            && isInstagram(url: url)
            && url.path(percentEncoded: true) == "/"
            && !(url.query ?? "").contains("variant=following")
    }

    // Never leaves Home on "For you": back to an earlier Following entry if there is one (no reload,
    // same place); otherwise a load, at most once per 10 s so we never fight Instagram in a reload
    // loop. A load inside that window waits for it to end instead of being skipped.
    private func returnToFollowing(_ url: URL) {
        if let following = webView.backForwardList.backList.last(where: { isFollowingFeed($0.url) }) {
            log("back to following (no reload)", following.url)
            webView.go(to: following)
            return
        }
        let wait = lastFeedCorrection.map { 10 - Date().timeIntervalSince($0) } ?? 0
        if wait <= 0 {
            lastFeedCorrection = Date()
            log("correct feed", url)
            loadFollowingFeed()
        } else if !feedCorrectionScheduled {
            feedCorrectionScheduled = true
            log("correct feed in \(Int(wait.rounded(.up))) s (throttle)", url)
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.feedCorrectionScheduled = false
                    if let current = self.webView.url, self.isForYouFeed(current) {
                        self.returnToFollowing(current)
                    }
                }
            }
        }
    }

    private func isFollowingFeed(_ url: URL) -> Bool {
        url.path(percentEncoded: true) == "/" && (url.query ?? "").contains("variant=following")
    }

    private func loadFollowingFeed() {
        if let rootPath = store.rootPath(of: tab) {
            load(path: rootPath, reason: "following correction")
        }
    }

    // Only http(s) ever leaves the app; WebKit handles about:, blob: and data: itself.
    private func isWebURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return scheme == "http" || scheme == "https"
    }

    // Like the native app, the old page stays visible (a snapshot) while the new one loads, until it
    // shows real content instead of Instagram's grey skeleton; at most 5 s.
    @objc private func handlePullToRefresh() {
        // Back at the top first, so the snapshot sits exactly where the reloaded page will be
        // (taken while pulled down, it was shifted by the spinner's height).
        logNativeScroll("pull-to-refresh (spinner ended, back to the top, snapshot cover)")
        refreshControl.endRefreshing()
        let scrollView = webView.scrollView
        scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: false)
        showRefreshCover()
        reload(reason: "pull-to-refresh")
    }

    private func showRefreshCover() {
        guard refreshCover == nil, let snapshot = webView.snapshotView(afterScreenUpdates: true) else { return }
        snapshot.frame = webView.bounds
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.center = CGPoint(x: snapshot.bounds.midX, y: 32)
        spinner.startAnimating()
        snapshot.addSubview(spinner)
        webView.addSubview(snapshot)
        refreshCover = snapshot
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            self?.hideRefreshCover()
        }
    }

    private func hideRefreshCover() {
        guard let cover = refreshCover else { return }
        refreshCover = nil
        UIView.animate(withDuration: 0.2) {
            cover.alpha = 0
        } completion: { _ in
            cover.removeFromSuperview()
        }
    }

    private func showPage() {
        guard !isPageVisible else { return }
        log("first draw", webView.url)
        firstDrawAt = .now
        isPageVisible = true
        store.didShowFirstPage()
    }

    private func finishRefreshing() {
        if refreshControl.isRefreshing {
            logNativeScroll("refresh spinner ended (page loaded)")
            refreshControl.endRefreshing()
        }
    }

    private func isInstagram(url: URL) -> Bool {
        guard let host = url.host?.lowercased() else {
            return true
        }
        return host == "instagram.com" || host.hasSuffix(".instagram.com")
    }

    // Opens an Instagram URL in the tab that owns it; returns false if that's this tab.
    private func routeToOwner(_ url: URL) -> Bool {
        let path = url.path(percentEncoded: true)
        guard let owner = store.owner(ofPath: path), owner != tab else { return false }
        log("route to \(owner.rawValue)", url)
        store.open(owner, path: path)
        // A tab that was showing the login page (e.g. logged in here) returns to its own start page.
        if BrowserStore.loggedOutPaths.contains(where: { self.path.hasPrefix($0) }), let rootPath = store.rootPath(of: tab) {
            load(path: rootPath, reason: "after login elsewhere")
        }
        return true
    }

    // The filter script found a reel on a page the route rules can't recognize (e.g. /p/<code>/).
    // Leaves it once; repeated or stale messages for another path are ignored.
    private func handleFilterMessage(_ body: Any) {
        guard let body = body as? [String: Any], let type = body["type"] as? String else { return }

        switch type {
        case "leave":
            guard let messagePath = body["path"] as? String, messagePath == path, messagePath != leftPath else { return }
            leftPath = messagePath
            leaveBlockedRoute()
        case "ownStory":
            if let active = body["active"] as? Bool {
                store.didReadOwnStory(active: active)
            }
        case "contentReady":
            hideRefreshCover()
            if !hasShownContent {
                hasShownContent = true
                log("content shown (first post image)", webView.url)
            }
        case "dialog":
            isCookieDialogOpen = body["cookies"] as? Bool ?? false
            if let open = body["open"] as? Bool, open != isDialogOpen {
                isDialogOpen = open
                log(open ? "dialog open" : "dialog closed", webView.url)
            }
        case "cookiesAnswered":
            isCookieDialogOpen = false
            store.cookieDialogWasAnswered(in: self)
        case "perf":
            if let text = body["text"] as? String {
                log("perf " + text, nil)
            }
        case "log":
            if let text = body["text"] as? String {
                // Debug tool (until Phase 7): the scroll view's state with every page-side scroll jump.
                log(text.hasPrefix("scroll jump") ? text + " | " + nativeScrollState() : text, webView.url)
            }
        case "openOwnStory":
            store.openOwnStoryViaProfile()
        case "getOwnStory":
            if tab == .home {
                setOwnStory(active: store.ownStoryActive)
            }
        case "dmBadge":
            if let badge = body["badge"] as? String {
                store.didReadDMBadge(badge, from: tab)
            }
        // The Unreel tab's "Hidden today": Home's feed only.
        case "feedHidden":
            if tab == .home, let kind = (body["kind"] as? String).flatMap({ HiddenDay.Kind(rawValue: $0) }), let id = body["id"] as? String {
                HiddenToday.shared.record(kind, id: id)
            }
        default:
            break
        }
    }

    // Home's "Your story" circle: whether you have an active story (from the Profile tab).
    func setOwnStory(active: Bool?) {
        Task {
            _ = try? await webView.callAsyncJavaScript(
                "if (window.__unreelSetOwnStory) { window.__unreelSetOwnStory(active); }",
                arguments: ["active": active.map { $0 as Any } ?? NSNull()],
                contentWorld: .defaultClient
            )
        }
    }

    // Profile tab: opens your story with Instagram's own avatar button on your profile, loading
    // `rootPath` first if the tab is elsewhere and waiting while it loads. Result: "opened", "none"
    // (no active story), "timeout" or "error".
    func openOwnStory(at rootPath: String, completion: @escaping (String) -> Void) {
        if path != rootPath {
            pendingOwnStory = completion
            load(path: rootPath, reason: "own story")
        } else if webView.isLoading {
            pendingOwnStory = completion
        } else {
            clickOwnStoryButton(completion)
        }
    }

    // A hidden Profile tab on a story goes back to your profile without any "closed" handling:
    // in-page back to that entry if there is one (no reload), a load otherwise.
    func leaveStories(to rootPath: String) {
        guard path.hasPrefix("/stories/") else { return }
        pendingOwnStory = nil
        if let entry = webView.backForwardList.backList.last(where: { $0.url.path(percentEncoded: true) == rootPath }) {
            log("left hidden story (back, no reload)", entry.url)
            webView.go(to: entry)
        } else {
            load(path: rootPath, reason: "left hidden story")
        }
    }

    private func clickOwnStoryButton(_ completion: @escaping (String) -> Void) {
        Task {
            let result = try? await webView.callAsyncJavaScript(
                "return await window.__unreelOpenOwnStory();",
                contentWorld: .defaultClient
            )
            completion(result as? String ?? "error")
        }
    }

    // Home tab: opens Instagram's "+" (Post / Story) menu.
    func openPlusMenu() {
        Task {
            _ = try? await webView.callAsyncJavaScript(
                "if (window.__unreelOpenPlusMenu) { window.__unreelOpenPlusMenu(); }",
                contentWorld: .defaultClient
            )
        }
    }

    func reload(reason: String) {
        pendingNavigationReason = reason
        webView.reload()
    }

    // The cookie consent was answered in another tab: the answer is in the shared cookies, so this
    // page shows it no more once it loads again.
    func reloadAfterCookieAnswer() {
        isCookieDialogOpen = false
        reload(reason: "cookies answered in another tab")
    }

    // Phase 5: a PIN toggle changed (see BrowserStore.applyPINToggles). User scripts apply from the next
    // load on, so the page loads again; a page freed to about:blank gets them when it's opened.
    func apply(_ newFilters: FilterEngine) {
        filters = newFilters
        let contentController = webView.configuration.userContentController
        contentController.removeAllUserScripts()
        Self.addUserScripts(to: contentController, filters: newFilters, tab: tab, username: store.username)
        guard unloadedPath == nil, let url = webView.url, isInstagram(url: url) else { return }
        reload(reason: "pin toggles changed")
    }

    private static func addUserScripts(to contentController: WKUserContentController, filters: FilterEngine,
                                       tab: BrowserStore.Tab, username: String?) {
        contentController.addUserScript(filters.userScript)
        // Our scripts run in the isolated content world (like the filter script): Instagram's code
        // never sees window.webkit.messageHandlers, a common in-app-browser signal.
        contentController.addUserScript(WKUserScript(
            source: onInstagramPagesOnly(navScript(tab: tab, username: username)),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: .defaultClient
        ))
        contentController.addUserScript(WKUserScript(
            source: onInstagramPagesOnly(pageDidDrawScript),
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true,
            in: .defaultClient
        ))
        // Debug tool (until Phase 7); it reaches the app only through the filter script.
        if let probe = pageWorldScript(scrollProbeScript) {
            contentController.addUserScript(probe)
        }
    }

    // Our scripts stop at their first line on Instagram's login pages and on any other site
    // (FilterEngine.authPaths): nothing of ours runs there.
    private static func onInstagramPagesOnly(_ source: String) -> String {
        "if (/(^|\\.)instagram\\.com$/.test(location.hostname) && !new RegExp(\"" + FilterEngine.authPathPattern
            + "\").test(location.pathname)) {\n" + source + "\n}"
    }

    // The page's own world is where Instagram's code can see what a script changes (patched browser
    // functions are a bot signal: build 116's scroll probe made the login's reCAPTCHA fail). So every
    // script or evaluation there is a debug tool: only with "Measure performance" on (read when the tab
    // is made, like the other switches), and never on a login page or another site. Add any new one here:
    //   1. scrollProbeScript, installed by pageWorldScript;
    //   2. logPageEnvironment (what the page sees of us), after a load (canRunInPageWorld);
    //   3. the debug menu's "Test reel link" (canRunInPageWorld).
    private static func pageWorldScript(_ source: String) -> WKUserScript? {
        guard DebugSwitches.measurePerformance else { return nil }
        return WKUserScript(source: onInstagramPagesOnly(source), injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page)
    }

    private var canRunInPageWorld: Bool {
        guard DebugSwitches.measurePerformance, let url = webView.url else { return false }
        return isInstagram(url: url) && !FilterEngine.isAuthPath(url.path(percentEncoded: true))
    }

    // A hidden tab whose web content process iOS killed reloads only when it is shown again.
    func reloadIfTerminated() {
        if let unloadedPath {
            self.unloadedPath = nil
            needsReloadAfterTermination = false
            pendingNavigationReason = "unloaded (memory warning)"
            if webView.canGoBack {
                webView.goBack()
            } else {
                load(path: unloadedPath, reason: "unloaded (memory warning)")
            }
            return
        }
        guard needsReloadAfterTermination else { return }
        needsReloadAfterTermination = false
        reload(reason: "web content process terminated while hidden")
    }

    // A hidden tab frees its page on a memory warning (about:blank, a back entry away) and comes
    // back like a tab terminated while hidden: when it's opened. False if there's nothing to free.
    func unload() -> Bool {
        guard unloadedPath == nil, !needsReloadAfterTermination, let url = webView.url, isInstagram(url: url) else { return false }
        unloadedPath = path
        pendingOwnStory = nil
        webView.load(URLRequest(url: URL(string: "about:blank")!))
        return true
    }

    // Back in the foreground, the web filter off: the last load failed with error 105 (blocked by the
    // content filter) loads again.
    func filterDidTurnOff() {
        filterReloads = 0
        if filterBlockedURL != nil {
            logEvent("foreground: last load was blocked by the content filter (105), loading again")
        }
        reloadFilterBlockedPage()
    }

    private func reloadFilterBlockedPage() {
        guard let url = filterBlockedURL else { return }
        filterBlockedURL = nil
        filterReloads += 1
        load(path: url.absoluteString, reason: "filter (c) off, page was blocked")
    }

    private func noteOffline(_ error: Error) {
        let error = error as NSError
        guard error.domain == NSURLErrorDomain, Self.offlineErrorCodes.contains(error.code) else { return }
        offlineURL = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL
        if !isOffline {
            isOffline = true
            logEvent("offline: the page didn't load (\(error.code)), showing Try again")
        }
    }

    // "Try again": the page that failed, else the current one.
    func retryAfterOffline() {
        isOffline = false
        if let url = offlineURL, isInstagram(url: url) {
            load(path: url.absoluteString, reason: "try again after offline")
        } else {
            reload(reason: "try again after offline")
        }
    }

    private func noteFilterBlock(_ error: Error) {
        let error = error as NSError
        guard error.domain == "WebKitErrorDomain", error.code == 105 else { return }
        let failingURL = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL
        filterBlockedURL = failingURL.flatMap { isInstagram(url: $0) ? $0 : nil } ?? URL(string: path, relativeTo: Self.instagramURL)?.absoluteURL
        // Blocked although Unreel has turned the filter off (it may take a moment to lift, or the
        // load started just before): again after 1 s, at most 3 loads in all.
        guard Protection.shared.isAwayFilterOff, filterReloads < 3 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            MainActor.assumeIsolated {
                self?.reloadFilterBlockedPage()
            }
        }
    }

    // Debug tool (until Phase 7): DOM and video counts of the page, every 30 s while visible.
    func logPageCounts() {
        guard unloadedPath == nil, !needsReloadAfterTermination else { return }
        Task {
            let result = try? await webView.callAsyncJavaScript(
                "return window.__unreelPageCounts ? window.__unreelPageCounts() : null;",
                contentWorld: .defaultClient
            )
            guard let text = result as? String else { return }
            lastPageCounts = (text, Date())
            log("page " + text, webView.url)
        }
    }

    // Debug tool (until Phase 7): "Test reel link" times the route guard, since no reel link is ever
    // on screen to tap (the content rules hide them all). Three runs navigate this tab to a made-up
    // reel the way the page would: Instagram's router (pushState, then popstate so it renders the
    // route), a plain link click and a full document load. Each logs the time from its start until
    // the tab is back on the page it was on: an in-page navigation ends in the URL observer (left,
    // then back), a full load in the navigation policy (cancelled before it leaves the page).
    private static let testReelPath = "/reel/DQx7kLmN2pA/"
    private static let testReelScripts = [
        ("pushState + popstate", #"history.pushState(null, "", path); window.dispatchEvent(new PopStateEvent("popstate", { state: null }));"#),
        ("link click", #"const link = document.createElement("a"); link.href = path; document.body.appendChild(link); link.click(); link.remove();"#),
        ("full load", "location.assign(path);"),
    ]

    func testReelLinks() async {
        guard canRunInPageWorld else {
            log("reel link test: needs Measure performance (page world), and not a login page", webView.url)
            return
        }
        for (method, script) in Self.testReelScripts {
            await testReelLink(method, script: script)
            try? await Task.sleep(for: .milliseconds(500))
        }
    }

    private func testReelLink(_ method: String, script: String) async {
        guard reelLinkTest == nil, let from = webView.url else { return }
        reelLinkTestCount += 1
        let id = reelLinkTestCount
        let start = ContinuousClock.now
        let back = await withCheckedContinuation { continuation in
            reelLinkTest = (id: id, from: from, left: false, done: continuation)
            Task {
                _ = try? await webView.callAsyncJavaScript(script, arguments: ["path": Self.testReelPath], contentWorld: .page)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                MainActor.assumeIsolated {
                    if let self, self.reelLinkTest?.id == id {
                        self.endReelLinkTest(back: false)
                    }
                }
            }
        }
        let ms = Int((ContinuousClock.now - start) / .milliseconds(1))
        log("reel link test (\(method)): " + (back ? "back in \(ms) ms" : "not back after \(ms) ms")
            + ", landed on \(webView.url?.absoluteString ?? "-")", nil)
    }

    private func endReelLinkTest(back: Bool) {
        guard let test = reelLinkTest else { return }
        reelLinkTest = nil
        test.done.resume(returning: back)
    }

    private func handleNavMessage(_ body: Any) {
        guard let body = body as? [String: Any], let type = body["type"] as? String else { return }

        switch type {
        case "username":
            if let value = body["value"] as? String,
               value.range(of: "^[A-Za-z0-9._]{1,30}$", options: .regularExpression) != nil {
                store.didReadUsername(value)
            }
        case "openTab":
            if let rawTab = body["tab"] as? String,
               let tab = BrowserStore.Tab(rawValue: rawTab),
               let path = body["path"] as? String,
               path.hasPrefix("/") {
                store.open(tab, path: path)
            }
        default:
            break
        }
    }
}

extension WebTab: WKScriptMessageHandler {
    nonisolated func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            switch message.name {
            case Self.pageDidDrawMessageName:
                showPage()
            case Self.navMessageName:
                handleNavMessage(message.body)
            case FilterEngine.messageName:
                handleFilterMessage(message.body)
            default:
                break
            }
        }
    }
}

extension WebTab: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        log("server redirect", webView.url)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        nativeJumpBudget = 100
        logPageEnvironment()
        if let pending = pendingOwnStory {
            pendingOwnStory = nil
            clickOwnStoryButton(pending)
        }
        // The page asks for the story state when it starts ("getOwnStory"); handed over again here,
        // e.g. for a page restored from the back-forward cache, where our scripts don't run again.
        if tab == .home, let active = store.ownStoryActive {
            setOwnStory(active: active)
        }
        isOffline = false
        showPage()
        finishRefreshing()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        logNavigationError(error)
        noteFilterBlock(error)
        noteOffline(error)
        hideRefreshCover()
        showPage()
        finishRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        logNavigationError(error)
        noteFilterBlock(error)
        noteOffline(error)
        hideRefreshCover()
        showPage()
        finishRefreshing()
    }

    // Every navigation we cancel (owner, 2026-11-14), with its host and frame, for the URL log.
    private func logCancelled(_ reason: String, _ url: URL, isMainFrame: Bool) {
        log("\(reason): cancelled (\(isMainFrame ? "main frame" : "subframe"), host \(url.host ?? url.scheme ?? "?"))", url)
    }

    // Debug tool (until Phase 7): e.g. a Screen Time block of instagram.com (Phase 4's browser-hole
    // experiment). Our own cancelled navigations show up too (WebKitErrorDomain 102).
    private func logNavigationError(_ error: Error) {
        let error = error as NSError
        log("navigation error \(error.domain) \(error.code): \(error.localizedDescription)",
            error.userInfo[NSURLErrorFailingURLErrorKey] as? URL ?? webView.url)
    }

    // iOS kills web content processes (e.g. in the background, under memory pressure). The visible
    // tab reloads at once (it would stay blank); a hidden one waits until it is shown.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        log("web content process terminated (iOS)", webView.url)
        // The page is gone, so its last counts (every 30 s while visible) are what's left.
        if let last = lastPageCounts {
            log("last page counts, \(Int(-last.at.timeIntervalSinceNow)) s before: \(last.text)", nil)
        }
        if store.selectedTab == tab {
            reload(reason: "web content process terminated")
        } else {
            needsReloadAfterTermination = true
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true

        // Checked in every frame and in every tab, always: the page must never launch the real
        // Instagram app (applink.instagram.com, instagram://) or the App Store.
        if filters.blocksAppLink(url) {
            logCancelled("blocked app link", url, isMainFrame: isMainFrame)
            decisionHandler(.cancel)
            return
        }

        guard isWebURL(url) else {
            let scheme = url.scheme?.lowercased()
            if scheme == "about" || scheme == "blob" || scheme == "data" {
                decisionHandler(.allow)
            } else {
                logCancelled("not a web link", url, isMainFrame: isMainFrame)
                decisionHandler(.cancel)
            }
            return
        }

        guard isMainFrame else {
            // Frames inside a page load (the login's captcha: google.com, gstatic.com, fbsbx.com); on a
            // login page their hosts go in the URL log.
            if let page = webView.url, isInstagram(url: page), FilterEngine.isAuthPath(page.path(percentEncoded: true)) {
                log("login page frame: \(url.host ?? "?")", url)
            }
            decisionHandler(.allow)
            return
        }

        log("navigate (\(navigationReason(navigationAction)))", url)

        guard isInstagram(url: url) else {
            logCancelled("opened in Safari", url, isMainFrame: true)
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        // "/" while logged out (owner, 2026-11-14): never Instagram's logged-out landing page, the login
        // page instead. "/?e=<code>" is how Instagram ends a failed login (build 117: a wrong password,
        // after the captcha) with no message there, so ours shows over the login page; the code is told
        // only by the URL, never by the page's text. Checked against the cookies as they are now, so the
        // load right after a login (its session cookie just set) goes through.
        if url.path(percentEncoded: true) == "/" {
            let errorCode = Self.loginErrorCode(url)
            if let errorCode {
                log("login error e=\(errorCode)", nil)
            }
            if store.isLoggedIn != true {
                Task {
                    if await store.checkLoggedIn() {
                        decideInstagramLoad(url, decisionHandler: decisionHandler)
                    } else {
                        log("logged out: the login page instead of \(errorCode == nil ? "/" : "/?e=…")", nil)
                        decisionHandler(.cancel)
                        if errorCode != nil {
                            store.showLoginError()
                        }
                        load(path: Self.loginPath, reason: "logged out")
                    }
                }
                return
            }
        }

        decideInstagramLoad(url, decisionHandler: decisionHandler)
    }

    private static let loginPath = "/accounts/login/"

    // The "e" parameter Instagram puts on "/" after a failed login: the code alone (letters and digits,
    // at most 20), for the URL log.
    private static func loginErrorCode(_ url: URL) -> String? {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "e" })?.value
        else { return nil }
        let code = String(value.filter { $0.isLetter || $0.isNumber }.prefix(20))
        return code.isEmpty ? nil : code
    }

    // The rest of the policy for a main-frame load of an Instagram page.
    private func decideInstagramLoad(_ url: URL, decisionHandler: (WKNavigationActionPolicy) -> Void) {
        // Full loads of "For you" (e.g. Instagram's redirect after login) become Following.
        if isForYouFeed(url) {
            log("for you load stopped", url)
            decisionHandler(.cancel)
            returnToFollowing(url)
            return
        }

        if routeToOwner(url) || filters.blocksRoute(url.path(percentEncoded: true)) {
            logCancelled("route", url, isMainFrame: true)
            decisionHandler(.cancel)
            // Debug tool (until Phase 7): a cancelled full load never left the page.
            if reelLinkTest != nil, url.path(percentEncoded: true) == Self.testReelPath {
                endReelLinkTest(back: true)
            }
            return
        }

        decisionHandler(.allow)
    }
}

extension WebTab: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard navigationAction.targetFrame == nil, let url = navigationAction.request.url else {
            return nil
        }

        guard !filters.blocksAppLink(url) else {
            logCancelled("blocked app link (new window)", url, isMainFrame: true)
            return nil
        }
        guard isWebURL(url) else {
            logCancelled("not a web link (new window)", url, isMainFrame: true)
            return nil
        }

        // A captcha's window from a login page stays in Unreel, in a sheet that shares the page's session,
        // so the login can finish (owner, 2026-11-14). Any other site still opens in Safari.
        if let page = webView.url, isInstagram(url: page), FilterEngine.isAuthPath(page.path(percentEncoded: true)),
           Self.isCaptchaHost(url) {
            log("login page window: opened in a sheet (host \(url.host ?? "?"))", url)
            return presentLoginWindow(configuration: configuration)
        }

        if !isInstagram(url: url) {
            log("new window: opened in Safari (host \(url.host ?? "?"))", url)
            UIApplication.shared.open(url)
        } else if !routeToOwner(url), !filters.blocksRoute(url.path(percentEncoded: true)) {
            log("new window: loaded here", url)
            webView.load(navigationAction.request)
        } else {
            logCancelled("route (new window)", url, isMainFrame: true)
        }

        return nil
    }

    // The page closed its window (window.close()): the sheet goes.
    func webViewDidClose(_ webView: WKWebView) {
        guard webView === loginWindow?.view else { return }
        log("login page window: closed by the page", webView.url)
        loginWindow?.dismiss(animated: true)
        loginWindow = nil
    }

    // The hosts a login's captcha uses (Google's reCAPTCHA, Meta's frame for it).
    private static let captchaHosts = ["google.com", "gstatic.com", "recaptcha.net", "fbsbx.com"]

    private static func isCaptchaHost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return captchaHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    // A web view made from the configuration WebKit hands us (so the page keeps a handle on it), shown in
    // a sheet over whatever is on screen; a swipe down closes it too.
    private func presentLoginWindow(configuration: WKWebViewConfiguration) -> WKWebView? {
        guard let presenter = Self.topViewController() else { return nil }
        let window = WKWebView(frame: .zero, configuration: configuration)
        window.uiDelegate = self
        let controller = UIViewController()
        controller.view = window
        presenter.present(controller, animated: true)
        loginWindow = controller
        return window
    }

    private static func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
