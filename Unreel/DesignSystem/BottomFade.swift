import SwiftUI

// The soft fade above a page's bottom button (the paywall's, onboarding's): what scrolls under it fades
// into the background instead of ending at a hard edge, so it reads as "scroll for more". It never takes
// taps.
struct BottomFade: View {
    var body: some View {
        LinearGradient(colors: [Theme.background.opacity(0), Theme.background], startPoint: .top, endPoint: .bottom)
            .frame(height: Theme.fadeHeight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
