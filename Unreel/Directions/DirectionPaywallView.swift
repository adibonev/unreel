#if DEBUG
import SwiftUI

// D2: the paywall in one direction's style, with PaywallView's content and String Catalog keys: the
// shield, the headline, the three benefits, the 48-hour line, the plans (prices and the trial from
// StoreKit, as in the real one), the main button, its terms and the links. Nothing is bought here.
struct DirectionPaywallView: View {
    let theme: DirectionTheme
    @State private var plan = Plan.yearly
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var shieldHeight: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 24

    private var purchases: Purchases { Purchases.shared }

    private var fadeHeight: CGFloat {
        theme.space * 5
    }

    var body: some View {
        ScrollView {
            VStack(spacing: theme.space * 3) {
                VStack(spacing: theme.space * 2) {
                    DirectionShield(theme: theme, height: shieldHeight)
                    Text("Instagram, without Reels.")
                        .font(theme.title)
                        .foregroundStyle(theme.primary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, theme.space * 2)
                VStack(alignment: .leading, spacing: theme.space * 2) {
                    benefit("eye.slash.fill", "Reels, Explore and suggested posts are hidden.")
                    benefit("person.2.fill", "Your friends' posts and stories stay.")
                    benefit("paperplane.fill", "Messages stay, with their notifications.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("Turning protection off or making it less strict needs the PIN, or waits 48 hours.")
                    .font(.footnote)
                    .foregroundStyle(theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: theme.space) {
                    ForEach(Plan.allCases, id: \.self) { item in
                        DirectionPlanCard(theme: theme, plan: item, product: purchases.products[item.productID],
                                          trialDays: purchases.trialDays(for: item), isSelected: item == plan) {
                            plan = item
                        }
                    }
                }
                // At accessibility sizes the footer follows the plans, as in the app.
                if dynamicTypeSize.isAccessibilitySize {
                    DirectionPaywallFooter(theme: theme, plan: plan)
                }
            }
            .padding(.horizontal, theme.space * 3)
            .padding(.vertical, theme.space * 2)
            // B2: room to scroll the last plan clear of the fade.
            .padding(.bottom, theme.fadesAboveFooter ? fadeHeight : 0)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            if !dynamicTypeSize.isAccessibilitySize {
                DirectionPaywallFooter(theme: theme, plan: plan)
                    .padding(.horizontal, theme.space * 3)
                    .padding(.top, theme.space * 2)
                    .padding(.bottom, theme.space)
                    .background(theme.background)
                    // B2: the plans fade out above the button instead of ending at a hard edge, so a plan
                    // under it reads as "scroll for more" (run 42892287362: on the iPhone SE only Yearly's
                    // top showed, Monthly and Lifetime were hidden under the button).
                    .background(alignment: .top) {
                        if theme.fadesAboveFooter {
                            LinearGradient(colors: [theme.background.opacity(0), theme.background], startPoint: .top, endPoint: .bottom)
                                .frame(height: fadeHeight)
                                .offset(y: -fadeHeight)
                                .allowsHitTesting(false)
                        }
                    }
            }
        }
        .background(theme.background.ignoresSafeArea())
        .tint(theme.accent)
        .task {
            await purchases.loadProducts()
        }
    }

    private func benefit(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: theme.space * 2) {
            Image(systemName: symbol)
                .font(.body)
                .foregroundStyle(theme.secondary)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(theme.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
#endif
