import SwiftUI
import UIKit

// Phase 6c: the custom paywall (SubscriptionStoreView can't show the lifetime purchase well):
// onboarding's last step, and the only screen without an entitlement (ContentView). Yearly is
// preselected. Prices, periods and the trial come from StoreKit; plan names and descriptions from our
// String Catalog. The button and its terms are pinned at the bottom, except at accessibility text sizes
// (they'd fill the screen), where they follow the plans.
struct PaywallView: View {
    private struct Benefit {
        let symbol: String
        let color: Color
        let text: LocalizedStringKey
    }

    // The What changes wording (IntroViews).
    private static let benefits = [
        Benefit(symbol: "eye.slash.fill", color: .red, text: "Reels, Explore and suggested posts are hidden."),
        Benefit(symbol: "person.2.fill", color: .unreelAccent, text: "Your friends' posts and stories stay."),
        Benefit(symbol: "paperplane.fill", color: .blue, text: "Messages stay, with their notifications."),
    ]

    @State private var plan = Plan.yearly
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var purchases: Purchases { Purchases.shared }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 76, height: 76)
                        .background(LinearGradient.unreel, in: RoundedRectangle(cornerRadius: 22))
                        .shadow(color: Color.unreelAccent.opacity(0.35), radius: 16, y: 8)
                        .accessibilityHidden(true)
                    Text("Instagram, without Reels.")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Self.benefits.indices, id: \.self) { index in
                        let benefit = Self.benefits[index]
                        HStack(spacing: 12) {
                            IconTile(symbol: benefit.symbol, color: benefit.color)
                            Text(benefit.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // The 48-hour rule (copilot-instructions §2.5), said before buying.
                Text("Turning protection off or making it less strict needs the PIN, or waits 48 hours.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if purchases.productsFailed, purchases.products.isEmpty {
                    VStack(spacing: 12) {
                        Label("Couldn't load the plans. Check your internet connection and try again.", systemImage: "wifi.exclamationmark")
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Try again") {
                            HomeLog.write("paywall: Try again")
                            Task { await purchases.loadProducts() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(purchases.isLoadingProducts)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .unreelCard()
                } else {
                    VStack(spacing: 12) {
                        ForEach(Plan.allCases, id: \.self) { item in
                            PlanCard(plan: item, product: purchases.products[item.productID], trialDays: purchases.trialDays(for: item),
                                     isSelected: item == plan) {
                                withAnimation(reduceMotion ? nil : .snappy) {
                                    plan = item
                                }
                            }
                        }
                    }
                }
                if dynamicTypeSize.isAccessibilitySize {
                    PaywallFooter(plan: plan)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .entranceEffect()
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            if !dynamicTypeSize.isAccessibilitySize {
                PaywallFooter(plan: plan)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background(Color(uiColor: .systemGroupedBackground))
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .tint(.unreelAccent)
        .sensoryFeedback(.selection, trigger: plan)
        .task {
            HomeLog.write("paywall: shown")
            await purchases.loadProducts()
        }
        // Once, when a trial, subscription or lifetime purchase ended (expired, refunded).
        .alert(Text("Your plan has ended"), isPresented: Binding(
            get: { purchases.isEndedNoticeShown },
            set: { if !$0 { purchases.dismissEndedNotice() } }
        )) {
            Button {
                HomeLog.write("ended notice: Open Shortcuts")
                UIApplication.shared.open(URL(string: "shortcuts://")!)
            } label: {
                Text("Open Shortcuts", tableName: "Penalty",
                     comment: "Banner in Unreel while the real Instagram app is blocked: button that opens Apple's Shortcuts app (use its name in this language).")
            }
            Button("OK", role: .cancel) {
                HomeLog.write("ended notice: OK")
            }
        } message: {
            Text("Protection is off: Screen Time no longer locks the real Instagram. To open it without coming here, delete the Unreel automation: in Shortcuts, tap Automation, swipe left on it and tap Delete.")
        }
    }
}
