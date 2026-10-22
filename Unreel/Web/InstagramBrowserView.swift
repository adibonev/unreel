import SwiftUI
import UIKit
import WebKit

struct InstagramBrowserView: View {
    var store: BrowserStore

    var body: some View {
        ZStack(alignment: .bottom) {
            // Fills the status bar area above the web views.
            Color(uiColor: .instagramBackground)
                .ignoresSafeArea()

            InstagramWebViewRepresentable(
                webView: store.selectedWebTab.webView,
                isPageVisible: store.selectedWebTab.isPageVisible
            )
            .ignoresSafeArea(edges: .bottom)

            // Only the tab bar animates; the web views never take part in SwiftUI animations.
            VStack {
                if !store.isTabBarHidden {
                    InstagramTabBar(tabs: store.visibleTabs, selectedTab: store.selectedTab) { tab in
                        store.select(tab)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.2), value: store.isTabBarHidden)
            .ignoresSafeArea(.keyboard)
        }
    }
}

struct InstagramTabBar: View {
    let tabs: [BrowserStore.Tab]
    let selectedTab: BrowserStore.Tab
    let onSelect: (BrowserStore.Tab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.self) { tab in
                Button {
                    onSelect(tab)
                } label: {
                    Image(systemName: tab == selectedTab ? tab.selectedSymbol : tab.symbol)
                        .font(.system(size: 22, weight: tab == selectedTab ? .semibold : .regular))
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(tab.title))
                .accessibilityAddTraits(tab == selectedTab ? .isSelected : [])
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .tabBarBackground()
        .padding(.horizontal, 24)
        .padding(.bottom, 4)
    }
}

private extension View {
    @ViewBuilder
    func tabBarBackground() -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.interactive(), in: Capsule())
        } else {
            background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        }
    }
}

private extension BrowserStore.Tab {
    var symbol: String {
        switch self {
        case .home: "house"
        case .search: "magnifyingglass"
        case .messages: "paperplane"
        case .profile: "person.crop.circle"
        }
    }

    var selectedSymbol: String {
        switch self {
        case .home: "house.fill"
        case .search: "magnifyingglass"
        case .messages: "paperplane.fill"
        case .profile: "person.crop.circle.fill"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .home: LocalizedStringResource("Home", comment: "Tab bar: Instagram home feed.")
        case .search: LocalizedStringResource("Search", comment: "Tab bar: Instagram search.")
        case .messages: LocalizedStringResource("Messages", comment: "Tab bar: Instagram direct messages.")
        case .profile: LocalizedStringResource("Profile", comment: "Tab bar: the user's own Instagram profile.")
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
        WebViewController()
    }

    func updateUIViewController(_ viewController: WebViewController, context: Context) {
        viewController.show(webView, isPageVisible: isPageVisible)
    }
}

// Holds every tab's web view; each is added once and never re-parented.
// Switching tabs only changes which one is visible.
final class WebViewController: UIViewController {
    private var webViews: [WKWebView] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    func show(_ webView: WKWebView, isPageVisible: Bool) {
        if !webViews.contains(webView) {
            webViews.append(webView)
            webView.alpha = isPageVisible ? 1 : 0
            webView.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(webView)
            NSLayoutConstraint.activate([
                webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ])
        }

        for other in webViews {
            other.isHidden = other !== webView
        }

        let alpha: CGFloat = isPageVisible ? 1 : 0
        guard webView.alpha != alpha else { return }
        UIView.animate(withDuration: 0.2) {
            webView.alpha = alpha
        }
    }
}
