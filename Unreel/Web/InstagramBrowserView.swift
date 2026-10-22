import Observation
import SwiftUI
import UIKit
import WebKit

struct InstagramBrowserView: View {
    var webViewStore: WebViewStore

    var body: some View {
        ZStack {
            // Fills the status bar area above the web view.
            Color(uiColor: .instagramBackground)
                .ignoresSafeArea()

            InstagramWebViewRepresentable(
                webView: webViewStore.webView,
                isPageVisible: webViewStore.isPageVisible
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

extension UIColor {
    // Instagram's page background, following the system appearance.
    static let instagramBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x0C / 255, green: 0x10 / 255, blue: 0x14 / 255, alpha: 1)
            : .white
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
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    func setPageVisible(_ isPageVisible: Bool) {
        let alpha: CGFloat = isPageVisible ? 1 : 0
        guard webView.alpha != alpha else { return }
        UIView.animate(withDuration: 0.2) {
            self.webView.alpha = alpha
        }
    }
}

@MainActor
@Observable
final class WebViewStore: NSObject {
    private static let pageDidDrawMessageName = "pageDidDraw"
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
        // Appended to WebKit's default user agent, which already carries the real iOS version.
        let iOSMajorVersion = UIDevice.current.systemVersion.split(separator: ".").first ?? "17"
        configuration.applicationNameForUserAgent = "Version/\(iOSMajorVersion).0 Mobile/15E148 Safari/604.1"

        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        contentController.add(self, name: Self.pageDidDrawMessageName)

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

        webView.load(URLRequest(url: Self.instagramURL))
    }

    @objc private func handlePullToRefresh() {
        webView.reload()
    }

    private func showPage() {
        guard !isPageVisible else { return }
        isPageVisible = true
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
            showPage()
        }
    }
}

extension WebViewStore: WKNavigationDelegate {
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
