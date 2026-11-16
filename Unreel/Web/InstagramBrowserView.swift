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

            if store.selectedWebTab?.isPageVisible != true {
                PageSkeleton()
            }

            if let selectedWebTab = store.selectedWebTab {
                InstagramWebViewRepresentable(
                    pages: store.createdWebTabs.map { WebPage(webView: $0.webView, isVisible: $0.isPageVisible) },
                    selectedWebView: selectedWebTab.webView,
                    isCovered: store.showsUnreel
                )
                .ignoresSafeArea(edges: .bottom)
                .coachMarkTarget(.feed)
            }

            // D8: the page didn't load for lack of a connection.
            if let selectedWebTab = store.selectedWebTab, selectedWebTab.isOffline, !store.showsUnreel {
                // Over a frame of the screen's own size: the loading skeleton behind is wider than the
                // screen, and the card took its width (D8 screenshots).
                Color.clear
                    .overlay {
                        OfflineNotice {
                            selectedWebTab.retryAfterOffline()
                        }
                        .padding(.horizontal, Theme.Space.l)
                    }
            }

            // Phase 6a: over the web views, which stay in place (hidden) under it.
            if store.showsUnreel {
                UnreelView(store: store)
            }

            // Only the tab bar animates; the web views never take part in SwiftUI animations.
            VStack {
                if !store.isTabBarHidden {
                    InstagramTabBar(
                        tabs: store.visibleTabs,
                        selectedTab: store.selectedTab,
                        showsUnreel: store.showsUnreel,
                        messagesBadge: store.dmBadge,
                        onSelectUnreel: { store.selectUnreel() }
                    ) { tab in
                        store.select(tab)
                    }
                    // Hidden debug tool (until Phase 7), only with the debug tools compiled in (D8).
                    .simultaneousGesture(LongPressGesture(minimumDuration: 2).onEnded { _ in
                        #if UNREEL_DEBUG_TOOLS
                        FilterDebugTool.present(store: store)
                        #endif
                    })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.2), value: store.isTabBarHidden)
            .ignoresSafeArea(.keyboard)
        }
        .coachMarks(isShown: showsCoachMarks)
        // Above the pages, not over them: Instagram's header stays visible.
        .safeAreaInset(edge: .top, spacing: 0) {
            if Protection.shared.isShielded {
                ShieldBanner()
            }
        }
        .alert(noticeTitle, isPresented: Binding(
            get: { PendingChanges.shared.notice != nil },
            set: { if !$0 { PendingChanges.shared.notice = nil } }
        ), presenting: PendingChanges.shared.notice) { notice in
            switch notice {
            case .stillStop:
                // The bold one.
                Button("Keep protection", role: .cancel) {
                    HomeLog.write("stop prompt: Keep protection")
                    PendingChanges.shared.cancel(.stopProtection)
                }
                Button("Stop anyway") {
                    HomeLog.write("stop prompt: Stop anyway")
                }
            case .stopped:
                Button {
                    HomeLog.write("stopped notice: Open Shortcuts")
                    UIApplication.shared.open(URL(string: "shortcuts://")!)
                } label: {
                    Text("Open Shortcuts", tableName: "Penalty",
                         comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Apple's Shortcuts app (use its name in this language).")
                }
                Button("OK", role: .cancel) {}
            }
        } message: { notice in
            switch notice {
            case .stillStop: stillStopMessage
            case .stopped: UnreelView.stoppedText
            }
        }
    }

    // D4.4: the first run's tips, once onboarding is done and a plan is active (not under the paywall).
    private var showsCoachMarks: Bool {
        Onboarding.shared.isDone && Purchases.shared.isEntitled == true
    }

    private var noticeTitle: Text {
        PendingChanges.shared.notice == .stopped ? Text("Protection is stopped") : Text("Still want to stop?")
    }

    // Phase 5b, on every open while "Stop protection" waits its 48 hours.
    private var stillStopMessage: Text {
        let streak = Protection.shared.streakDays
        let remaining = PendingChanges.shared.remaining(.stopProtection) ?? 0
        let stops = Text("Protection stops in \(Duration.seconds(remaining).formatted(.units(allowed: [.hours, .minutes], width: .wide))).")
        return streak > 0 ? Text("You'll lose your \(streak)-day streak.") + Text(verbatim: " ") + stops : stops
    }
}

// Home, Search, Unreel, Messages, Profile: Unreel's own tab is in the middle, where Instagram has Reels.
struct InstagramTabBar: View {
    private enum Item: Hashable {
        case web(BrowserStore.Tab)
        case unreel
    }

    let tabs: [BrowserStore.Tab]
    let selectedTab: BrowserStore.Tab
    let showsUnreel: Bool
    let messagesBadge: BrowserStore.DMBadge
    let onSelectUnreel: () -> Void
    let onSelect: (BrowserStore.Tab) -> Void

    private var items: [Item] {
        var items = tabs.map(Item.web)
        items.insert(.unreel, at: min(2, items.count))
        return items
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.self) { item in
                switch item {
                case .web(let tab):
                    let selected = !showsUnreel && tab == selectedTab
                    button(selected: selected, title: Text(tab.title), badge: tab == .messages ? messagesBadge : .none,
                           coachMark: tab == .messages ? .messages : nil) {
                        onSelect(tab)
                    } icon: {
                        Image(systemName: selected ? tab.selectedSymbol : tab.symbol)
                            .font(.system(size: 22, weight: selected ? .semibold : .regular))
                    }
                case .unreel:
                    // Unreel's mark (the app icon's): outlined, solid when selected, like Instagram's icons.
                    button(selected: showsUnreel, title: Text(verbatim: "Unreel"), badge: .none, tint: .unreelAccent,
                           coachMark: .unreelTab) {
                        onSelectUnreel()
                    } icon: {
                        UnreelMarkShape(isFilled: showsUnreel)
                            .frame(width: 24 * UnreelMarkShape.aspectRatio, height: 24)
                    }
                }
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .tabBarBackground()
        .padding(.horizontal, 24)
        .padding(.bottom, 4)
    }

    // Unreel's own tab carries its accent; Instagram's tabs stay neutral. The Unreel and Messages tabs are
    // coach marks' targets (D4.4).
    private func button<Icon: View>(selected: Bool, title: Text, badge: BrowserStore.DMBadge, tint: Color = .primary,
                                    coachMark: CoachMarks.Mark? = nil,
                                    action: @escaping () -> Void, @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: action) {
            icon()
                .foregroundStyle(tint)
                .overlay(alignment: .topTrailing) {
                    DMBadgeView(badge: badge)
                }
                .frame(maxWidth: .infinity, minHeight: 54)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .coachMarkTarget(coachMark)
    }
}

// Instagram's unread DM count on the Messages tab, in Instagram's red: the number, or a dot when
// Instagram shows something that isn't one.
private struct DMBadgeView: View {
    let badge: BrowserStore.DMBadge

    var body: some View {
        switch badge {
        case .none:
            EmptyView()
        case .dot:
            Circle()
                .fill(Color.red)
                .frame(width: 8, height: 8)
                .offset(x: 3, y: -1)
        case .count(let count):
            Text(verbatim: count)
                .font(.caption2.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
                .frame(minWidth: 17, minHeight: 17)
                .background(Capsule().fill(Color.red))
                .offset(x: 9, y: -7)
        }
    }
}

// Native placeholder in Instagram's layout while a tab's first page loads.
struct PageSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The stories row runs off the right edge, drawn over a frame of the page's width, so it never
            // makes the page wider than the screen (D8: six circles are 478 pt, and everything drawn over
            // the skeleton, like the offline card, took that width).
            Color.clear
                .frame(height: 64)
                .overlay(alignment: .leading) {
                    HStack(spacing: 14) {
                        ForEach(0..<6, id: \.self) { _ in
                            Circle().frame(width: 64, height: 64)
                        }
                    }
                }
                .clipped()
            HStack(spacing: 10) {
                Circle().frame(width: 32, height: 32)
                RoundedRectangle(cornerRadius: 4).frame(width: 120, height: 12)
            }
            Rectangle()
                .aspectRatio(1, contentMode: .fit)
                .padding(.horizontal, -12)
            RoundedRectangle(cornerRadius: 4).frame(width: 220, height: 12)
            RoundedRectangle(cornerRadius: 4).frame(width: 150, height: 12)
        }
        .padding(.horizontal, 12)
        .padding(.top, 60)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(Color.primary.opacity(0.08))
        .clipped()
        .accessibilityHidden(true)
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

struct WebPage {
    let webView: WKWebView
    let isVisible: Bool
}

struct InstagramWebViewRepresentable: UIViewControllerRepresentable {
    let pages: [WebPage]
    let selectedWebView: WKWebView
    // Unreel's screen is over them: every web view is hidden, like a tab that isn't selected.
    let isCovered: Bool

    func makeUIViewController(context: Context) -> WebViewController {
        WebViewController()
    }

    func updateUIViewController(_ viewController: WebViewController, context: Context) {
        viewController.update(pages: pages, selectedWebView: isCovered ? nil : selectedWebView)
    }
}

// Holds every tab's web view, preloaded ones included; each is added once and never
// re-parented. Switching tabs only changes which one is visible.
final class WebViewController: UIViewController {
    private var webViews: [WKWebView] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    func update(pages: [WebPage], selectedWebView: WKWebView?) {
        for page in pages {
            let webView = page.webView
            let alpha: CGFloat = page.isVisible ? 1 : 0

            if !webViews.contains(webView) {
                webViews.append(webView)
                webView.alpha = alpha
                webView.translatesAutoresizingMaskIntoConstraints = false
                view.addSubview(webView)
                NSLayoutConstraint.activate([
                    webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                    webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                    webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                    webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                ])
            }

            webView.isHidden = webView !== selectedWebView

            // Only the visible web view fades in; background ones just switch.
            guard webView.alpha != alpha else { continue }
            if webView === selectedWebView {
                UIView.animate(withDuration: 0.2) {
                    webView.alpha = alpha
                }
            } else {
                webView.alpha = alpha
            }
        }
    }
}
