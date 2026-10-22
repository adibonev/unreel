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

            if Diagnostics.hostMode == .view {
                InstagramPlainWebViewRepresentable(
                    webView: webViewStore.webView,
                    isPageVisible: webViewStore.isPageVisible
                )
                .ignoresSafeArea()
            } else {
                InstagramWebViewRepresentable(
                    webView: webViewStore.webView,
                    isPageVisible: webViewStore.isPageVisible
                )
                .ignoresSafeArea()
            }
        }
    }
}

struct InstagramPlainWebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView
    let isPageVisible: Bool

    func makeUIView(context: Context) -> WKWebView {
        webView.alpha = isPageVisible ? 1 : 0
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        webView.fade(visible: isPageVisible)
    }
}

struct InstagramWebViewRepresentable: UIViewControllerRepresentable {
    let webView: WKWebView
    let isPageVisible: Bool

    func makeUIViewController(context: Context) -> WebViewController {
        WebViewController(webView: webView, isPageVisible: isPageVisible)
    }

    func updateUIViewController(_ viewController: WebViewController, context: Context) {
        viewController.setPageVisible(isPageVisible)
    }
}

final class WebViewController: UIViewController {
    private let webView: WKWebView

    init(webView: WKWebView, isPageVisible: Bool) {
        self.webView = webView
        webView.alpha = isPageVisible ? 1 : 0
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    func setPageVisible(_ isPageVisible: Bool) {
        webView.fade(visible: isPageVisible)
    }
}

extension WKWebView {
    func fade(visible: Bool) {
        let alpha: CGFloat = visible ? 1 : 0
        guard self.alpha != alpha else { return }
        UIView.animate(withDuration: 0.2) {
            self.alpha = alpha
        }
    }
}

@MainActor
@Observable
final class WebViewStore: NSObject {
    private static let pageDidDrawMessageName = "pageDidDraw"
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

    private let startURL = Diagnostics.startURL

    override init() {
        let contentController = WKUserContentController()
        if Diagnostics.injectsPageDidDraw {
            let drawScript = WKUserScript(
                source: Self.pageDidDrawScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
            contentController.addUserScript(drawScript)
        }

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController = contentController
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.allowsInlineMediaPlayback = true

        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        if Diagnostics.injectsPageDidDraw {
            contentController.add(self, name: Self.pageDidDrawMessageName)
        }

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.customUserAgent = Self.mobileSafariUserAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = Diagnostics.automaticContentInset ? .automatic : .never

        webView.load(URLRequest(url: startURL))
    }

    private func showPage() {
        guard !isPageVisible else { return }
        isPageVisible = true
    }

    // A custom diagnostics start URL keeps every link in the web view.
    private func staysInApp(url: URL) -> Bool {
        startURL != Diagnostics.defaultStartURL || isInstagram(url: url)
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
            showPage()
        }
    }
}

extension WebViewStore: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        showPage()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showPage()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showPage()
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

        guard staysInApp(url: url) else {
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

        if staysInApp(url: url) {
            webView.load(navigationAction.request)
        } else {
            UIApplication.shared.open(url)
        }

        return nil
    }
}
