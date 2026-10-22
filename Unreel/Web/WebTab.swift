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

    // Hides Instagram's bottom nav and "Use the app" banner, reads the username from the nav and
    // sends links that belong to another native tab to the app. Matches by href and structure only, never by text.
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
          style.textContent = "[data-unreel-nav], [data-unreel-hidden] { display: none !important; }";
          document.documentElement.appendChild(style);

          // Fallback: hide the fixed or sticky element around an app-store / open-in-app link.
          const hideAppBanner = function() {
            const links = document.querySelectorAll(
              'a[href*="apps.apple.com"], a[href*="itunes.apple.com"], a[href^="instagram://"], a[href*="applink.instagram.com"]'
            );
            for (const link of links) {
              if (link.closest("[data-unreel-hidden]")) {
                continue;
              }
              let node = link;
              while (node && node !== document.body) {
                const position = getComputedStyle(node).position;
                if (position === "fixed" || position === "sticky") {
                  node.setAttribute("data-unreel-hidden", "");
                  break;
                }
                node = node.parentElement;
              }
            }
          };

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

          let scheduled = false;
          new MutationObserver(function() {
            if (scheduled) {
              return;
            }
            scheduled = true;
            requestAnimationFrame(function() {
              scheduled = false;
              findNav();
              hideAppBanner();
            });
          }).observe(document.documentElement, { childList: true, subtree: true });

          const ownerOf = function(path) {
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
    private(set) var path: String

    @ObservationIgnored private unowned let store: BrowserStore
    @ObservationIgnored private let refreshControl = UIRefreshControl()
    @ObservationIgnored private var urlObservation: NSKeyValueObservation?

    init(tab: BrowserStore.Tab, path: String, store: BrowserStore) {
        self.tab = tab
        self.path = path
        self.store = store

        // Every tab gets the same scripts; the nav script also carries the tab it runs in.
        let contentController = WKUserContentController()
        contentController.addUserScript(WKUserScript(
            source: Self.navScript(tab: tab, username: store.username),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        contentController.addUserScript(WKUserScript(
            source: Self.pageDidDrawScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController = contentController
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.allowsInlineMediaPlayback = true
        // Appended to WebKit's default user agent, which already carries the real iOS version.
        let iOSMajorVersion = UIDevice.current.systemVersion.split(separator: ".").first ?? "17"
        configuration.applicationNameForUserAgent = "Version/\(iOSMajorVersion).0 Mobile/15E148 Safari/604.1"

        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        contentController.add(self, name: Self.pageDidDrawMessageName)
        contentController.add(self, name: Self.navMessageName)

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

        // Instagram navigates in-page with pushState, which the navigation delegate doesn't see.
        urlObservation = webView.observe(\.url, options: [.new]) { [weak self] webView, _ in
            MainActor.assumeIsolated {
                guard let self, let url = webView.url else { return }
                self.path = url.path(percentEncoded: true)
            }
        }

        load(path: path)
    }

    func load(path: String) {
        guard let url = URL(string: path, relativeTo: Self.instagramURL) else { return }
        webView.load(URLRequest(url: url.absoluteURL))
    }

    func scrollToTop() {
        let scrollView = webView.scrollView
        scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: true)
    }

    @objc private func handlePullToRefresh() {
        webView.reload()
    }

    private func showPage() {
        guard !isPageVisible else { return }
        isPageVisible = true
        store.didShowFirstPage()
    }

    private func finishRefreshing() {
        if refreshControl.isRefreshing {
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
        store.open(owner, path: path)
        return true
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
            default:
                break
            }
        }
    }
}

extension WebTab: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        showPage()
        finishRefreshing()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showPage()
        finishRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showPage()
        finishRefreshing()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard
            navigationAction.targetFrame?.isMainFrame ?? true,
            let url = navigationAction.request.url
        else {
            decisionHandler(.allow)
            return
        }

        guard isInstagram(url: url) else {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        if routeToOwner(url) {
            decisionHandler(.cancel)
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

        if !isInstagram(url: url) {
            UIApplication.shared.open(url)
        } else if !routeToOwner(url) {
            webView.load(navigationAction.request)
        }

        return nil
    }
}
