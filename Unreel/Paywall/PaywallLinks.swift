import SwiftUI

// The paywall's last row (a column when it doesn't fit): Restore Purchases, Terms of Use, Privacy Policy.
struct PaywallLinks: View {
    // Apple's standard EULA.
    static let termsOfUseURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    // Placeholder until Phase 7 publishes ours.
    static let privacyPolicyURL = URL(string: "https://unreel-site-pied.vercel.app/privacy.html")!

    private var purchases: Purchases { Purchases.shared }

    var body: some View {
        Button("Restore Purchases") {
            Task {
                await purchases.restore()
            }
        }
        .disabled(purchases.isPurchasing || purchases.isRestoring)
        Link("Terms of Use", destination: Self.termsOfUseURL)
        Link("Privacy Policy", destination: Self.privacyPolicyURL)
    }
}
