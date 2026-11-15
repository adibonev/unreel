import StoreKit
import SwiftUI

// Under the plans: a note (Ask to Buy, a failed purchase, nothing to restore), the button for the
// selected plan, what it bills and how it renews (App Review's required terms), then Restore Purchases,
// Terms of Use and Privacy Policy. D3: in the design system (the primary button, footnote terms).
struct PaywallFooter: View {
    let plan: Plan
    @Environment(\.purchase) private var purchase

    private var purchases: Purchases { Purchases.shared }
    private var product: Product? { purchases.products[plan.productID] }
    private var trialDays: Int? { purchases.trialDays(for: plan) }

    var body: some View {
        VStack(spacing: Theme.Space.s) {
            if let notice = purchases.notice {
                Group {
                    switch notice {
                    case .pending:
                        Label("Waiting for approval. Unreel unlocks as soon as the purchase is approved.", systemImage: "hourglass")
                    case .failed:
                        Label("Something went wrong with the App Store. Check your internet connection and try again.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Theme.warning)
                    case .nothingToRestore:
                        Label("No earlier purchase was found for this Apple Account.", systemImage: "info.circle")
                    }
                }
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Task {
                    await purchases.purchase(plan) { try await purchase($0) }
                }
            } label: {
                Group {
                    if purchases.isPurchasing {
                        ProgressView()
                            .tint(Theme.onAccent)
                    } else if plan == .lifetime {
                        Text("Buy lifetime")
                    } else if let trialDays {
                        Text("Start \(trialDays)-day free trial")
                    } else {
                        Text("Subscribe")
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            // Lifetime can't be bought twice: owned, its button stays off (Restore Purchases stays).
            .disabled(product == nil || purchases.isPurchasing || purchases.isRestoring
                      || (plan == .lifetime && purchases.isOwned(.lifetime)))
            if let product {
                terms(price: product.displayPrice)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.m) {
                    PaywallLinks()
                }
                VStack(spacing: Theme.Space.xs) {
                    PaywallLinks()
                }
            }
            .font(.footnote.weight(.semibold))
            .tint(Theme.secondary)
        }
    }

    // What's billed when, and how to cancel.
    private func terms(price: String) -> Text {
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
