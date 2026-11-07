import SwiftUI

struct ContentView: View {
    var store: BrowserStore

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
    }
}

enum ProductID {
    static let monthly = "com.adi.unreel.monthly"
    static let yearly = "com.adi.unreel.yearly"
    static let lifetime = "com.adi.unreel.lifetime"
    static let all = [monthly, yearly, lifetime]
}
