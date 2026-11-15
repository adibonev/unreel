import SwiftUI

struct ContentView: View {
    var store: BrowserStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var milestone: MilestoneMoment?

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
        // D5: a streak milestone's moment, over the current tab, on the first open it's due.
        .sheet(item: $milestone) { moment in
            MilestoneSheet(days: moment.days) {
                Milestones.shared.markShown(moment.days)
            }
        }
        .onChange(of: dueMilestone, initial: true) { _, due in
            if let due, milestone == nil {
                milestone = MilestoneMoment(days: due)
            }
        }
    }

    // Never during onboarding, under the paywall or on a login page: then it waits for the next open that
    // isn't (Milestones checks protection, the streak and a waiting stop). Read again on every return to
    // the app, so a new day's milestone shows on the first open that day.
    private var dueMilestone: Int? {
        guard scenePhase == .active, Onboarding.shared.isDone, Purchases.shared.isEntitled == true,
              store.isLoggedIn == true, !store.isOnLoginPage else { return nil }
        return Milestones.shared.due()
    }
}

enum ProductID {
    static let monthly = "com.adi.unreel.monthly"
    static let yearly = "com.adi.unreel.yearly"
    static let lifetime = "com.adi.unreel.lifetime"
    static let all = [monthly, yearly, lifetime]
}
