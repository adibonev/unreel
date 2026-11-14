import SwiftUI

struct ContentView: View {
    var store: BrowserStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The browser runs from the start: onboarding's login step is Instagram's own login.
        ZStack {
            InstagramBrowserView(store: store)
            if !Onboarding.shared.isDone {
                OnboardingView(store: store)
            } else if Purchases.shared.isEntitled == false {
                // 6c's hard paywall: only the paywall without an entitlement (protection is off then).
                PaywallView()
            }
        }
        // Our message after a failed login, over the login page (also during onboarding's login step).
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
        // Behind everything, in Instagram's page color.
        .background(Color(uiColor: .instagramBackground).ignoresSafeArea())
    }
}

enum ProductID {
    static let monthly = "com.adi.unreel.monthly"
    static let yearly = "com.adi.unreel.yearly"
    static let lifetime = "com.adi.unreel.lifetime"
    static let all = [monthly, yearly, lifetime]
}
