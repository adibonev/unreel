import Observation
import SwiftUI
import UIKit
import WebKit

struct InstagramBrowserView: View {
    var webViewStore: WebViewStore

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            InstagramWebViewRepresentable(webViewStore: webViewStore)
                .ignoresSafeArea()
                .opacity(webViewStore.isPageVisible ? 1 : 0)
                .animation(.easeInOut(duration: 0.2), value: webViewStore.isPageVisible)
        }
    }
}

struct InstagramWebViewRepresentable: UIViewRepresentable {
    let webViewStore: WebViewStore

    func makeUIView(context: Context) -> WKWebView {
        webViewStore.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

@MainActor
@Observable
final class WebViewStore: NSObject {
    private static let pageDidDrawMessageName = "pageDidDraw"
    private static let instagramURL = URL(string: "https://www.instagram.com/")!
    private static let mobileSafariUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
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

    let webView: WKWebView
    var isPageVisible = false

    private let refreshControl = UIRefreshControl()

    override init() {
        let contentController = WKUserContentController()
        let drawScript = WKUserScript(
            source: Self.pageDidDrawScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        )
        contentController.addUserScript(drawScript)

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController = contentController
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.allowsInlineMediaPlayback = true

        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        contentController.add(self, name: Self.pageDidDrawMessageName)

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.customUserAgent = Self.mobileSafariUserAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        refreshControl.addTarget(self, action: #selector(handlePullToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        webView.load(URLRequest(url: Self.instagramURL))
    }

    @objc private func handlePullToRefresh() {
        webView.reload()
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
}

extension WebViewStore: WKScriptMessageHandler {
    nonisolated func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.pageDidDrawMessageName else { return }
        Task { @MainActor in
            isPageVisible = true
        }
    }
}

extension WebViewStore: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isPageVisible = true
        finishRefreshing()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isPageVisible = true
        finishRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isPageVisible = true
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

        decisionHandler(.allow)
    }
}

extension WebViewStore: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard navigationAction.targetFrame == nil, let url = navigationAction.request.url else {
            return nil
        }

        if isInstagram(url: url) {
            webView.load(navigationAction.request)
        } else {
            UIApplication.shared.open(url)
        }

        return nil
    }
}
