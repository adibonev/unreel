import SwiftUI

// The paywall's last row (a column when it doesn't fit): Restore Purchases, Terms of Use, Privacy Policy.
// Terms of Use is Apple's standard EULA; the Privacy Policy is our website's, in the app's language
// (SiteLinks).
struct PaywallLinks: View {
    private var purchases: Purchases { Purchases.shared }

    var body: some View {
        Button("Restore Purchases") {
            Task {
                await purchases.restore()
            }
        }
        .disabled(purchases.isPurchasing || purchases.isRestoring)
        Link("Terms of Use", destination: SiteLinks.termsOfUse)
        Link("Privacy Policy", destination: SiteLinks.privacyPolicy)
    }
}
