import SwiftUI

// A soft fade into the background at a scroll area's edge: above a page's bottom button (onboarding's,
// like the paywall's), and a short one under onboarding's progress bar. What scrolls under it fades out
// instead of ending at a hard edge, so it reads as "scroll for more". It never takes taps.
struct EdgeFade: View {
    var edge: VerticalEdge = .bottom
    var height: CGFloat = Theme.fadeHeight

    var body: some View {
        LinearGradient(colors: [Theme.background.opacity(0), Theme.background],
                       startPoint: edge == .bottom ? .top : .bottom, endPoint: edge == .bottom ? .bottom : .top)
            .frame(height: height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
