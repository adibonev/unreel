import SwiftUI

struct ContentView: View {
    var store: BrowserStore
    // Onboarding's login card: the web view ends above it, so Instagram's viewport is only what's visible
    // (build 90: its cookie dialog, fixed to the viewport's bottom, had its buttons under the card).
    // Always applied (0 without the card), so the long-lived web view keeps its place in the hierarchy.
    @State private var loginCardHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The browser runs from the start: onboarding's login step is Instagram's own login.
        ZStack {
            InstagramBrowserView(store: store)
                .padding(.bottom, loginCardHeight)
            if !Onboarding.shared.isDone {
                OnboardingView(store: store, loginCardHeight: $loginCardHeight)
            } else if Purchases.shared.isEntitled == false {
                // 6c's hard paywall: only the paywall without an entitlement (protection is off then).
                PaywallView()
            }
        }
        // Our message after a failed login, over the login page (and over onboarding's login card).
        .overlay(alignment: .top) {
            if store.showsLoginError {
                LoginErrorBanner {
                    store.dismissLoginError()
                }
                .padding(.horizontal, Theme.Space.m)
                .padding(.top, Theme.Space.xs)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .smooth, value: store.showsLoginError)
        // Around the login card, instead of the web page that used to run under it.
        .background(Color(uiColor: .instagramBackground).ignoresSafeArea())
    }
}

enum ProductID {
    static let monthly = "com.adi.unreel.monthly"
    static let yearly = "com.adi.unreel.yearly"
    static let lifetime = "com.adi.unreel.lifetime"
    static let all = [monthly, yearly, lifetime]
}
