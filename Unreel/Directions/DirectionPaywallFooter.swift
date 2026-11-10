#if DEBUG
import SwiftUI

// D2: the paywall's footer in a direction's style, with PaywallFooter's keys: the main button (the
// accent; in C with its glow), what it bills and the links. The button buys nothing here.
struct DirectionPaywallFooter: View {
    let theme: DirectionTheme
    let plan: Plan

    private var purchases: Purchases { Purchases.shared }

    var body: some View {
        let trialDays = purchases.trialDays(for: plan)
        VStack(spacing: theme.space * 2) {
            Group {
                if plan == .lifetime {
                    Text("Buy lifetime")
                } else if let trialDays {
                    Text("Start \(trialDays)-day free trial")
                } else {
                    Text("Subscribe")
                }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, theme.space * 2)
            .background(theme.accent, in: RoundedRectangle(cornerRadius: theme.controlRadius, style: .continuous))
            .shadow(color: theme.shield == .glow ? theme.accent.opacity(0.5) : .clear, radius: theme.space * 2, y: theme.space)
            if let price = purchases.products[plan.productID]?.displayPrice {
                terms(price: price, trialDays: trialDays)
                    .font(.footnote)
                    .foregroundStyle(theme.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: theme.space * 2) {
                    PaywallLinks()
                }
                VStack(spacing: theme.space) {
                    PaywallLinks()
                }
            }
            .font(.footnote.weight(.semibold))
            .tint(theme.secondary)
        }
    }

    // PaywallFooter's terms, the same keys.
    private func terms(price: String, trialDays: Int?) -> Text {
        let space = Text(verbatim: " ")
        switch (plan, trialDays) {
        case (.lifetime, _):
            return Text("One payment of \(price). No subscription.")
        case (.yearly, let days?):
            return Text("Free for \(days) days, then \(price) per year.") + space
                + Text("Renews automatically until you cancel. Cancel anytime in Settings at least 24 hours before the trial ends and you won't be charged.")
        case (.monthly, let days?):
            return Text("Free for \(days) days, then \(price) per month.") + space
                + Text("Renews automatically until you cancel. Cancel anytime in Settings at least 24 hours before the trial ends and you won't be charged.")
        case (.yearly, nil):
            return Text("Billed \(price) per year.") + space
                + Text("Renews automatically until you cancel. Cancel anytime in Settings at least 24 hours before the current period ends.")
        case (.monthly, nil):
            return Text("Billed \(price) per month.") + space
                + Text("Renews automatically until you cancel. Cancel anytime in Settings at least 24 hours before the current period ends.")
        }
    }
}
#endif
