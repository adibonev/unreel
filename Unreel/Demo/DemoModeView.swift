import SwiftUI

// App Review's demo (DemoMode), over onboarding's login step: the app's own tab bar (InstagramTabBar) with
// the demo's Home and Unreel tab. Search, Messages and Profile show Instagram's own pages in the app, which
// need a login, so here they say that. On top, a "Demo mode" label and "Exit demo", which closes the demo
// and goes back to the login step.
struct DemoModeView: View {
    private enum Screen: Hashable {
        case web(BrowserStore.Tab)
        case unreel
    }

    @State private var screen = Screen.web(.home)

    private var selectedTab: BrowserStore.Tab {
        if case .web(let tab) = screen {
            return tab
        }
        return .home
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch screen {
                case .web(.home):
                    DemoFeedView()
                case .web:
                    loginOnlyTab
                case .unreel:
                    DemoUnreelView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            InstagramTabBar(
                tabs: BrowserStore.Tab.allCases,
                selectedTab: selectedTab,
                showsUnreel: screen == .unreel,
                messagesBadge: .none,
                onSelectUnreel: { screen = .unreel }
            ) { tab in
                screen = .web(tab)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            demoBar
        }
        .background(Theme.background.ignoresSafeArea())
        .tint(Theme.accent)
        .sensoryFeedback(.selection, trigger: screen)
    }

    // Always on top, on every tab.
    private var demoBar: some View {
        HStack(spacing: Theme.Space.s) {
            StatusPill(Text("Demo mode"), dot: Theme.mark)
            Spacer(minLength: Theme.Space.xs)
            Button("Exit demo") {
                DemoMode.shared.exit()
            }
            .buttonStyle(SecondaryButtonStyle(isCompact: true))
        }
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.xxs)
        .background(Theme.card)
        .overlay(alignment: .bottom) {
            RowDivider(leading: 0)
        }
    }

    private var loginOnlyTab: some View {
        VStack(spacing: Theme.Space.m) {
            Image(systemName: "globe")
                .font(.largeTitle)
                .foregroundStyle(Theme.secondary)
                .accessibilityHidden(true)
            Text("Here Unreel shows Instagram's own page, so it needs a login. The demo covers your Feed and the Unreel tab.")
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .instagramBackground).ignoresSafeArea())
    }
}
