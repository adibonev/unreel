import SwiftUI
import UIKit

// Phase 6c: the custom paywall (SubscriptionStoreView can't show the lifetime purchase well):
// onboarding's last step, and the only screen without an entitlement (ContentView). Yearly is
// preselected. Prices, periods and the trial come from StoreKit; plan names and descriptions from our
// String Catalog. The button and its terms are pinned at the bottom, except at accessibility text sizes
// (they'd fill the screen), where they follow the plans.
//
// D3 (owner, 2026-11-10): in the design system (direction B2). The plans fade out above the button
// instead of ending at a hard edge. On short heights (the iPhone SE, any screen where the regular order
// wouldn't show Yearly and Monthly with their prices above the button; measured, not by model) the
// shield gets smaller and the benefits and the 48-hour line move below the plans. Nothing is removed,
// taller phones keep the regular order, and at accessibility sizes the page scrolls as before.
struct PaywallView: View {
    // Closes the paywall when it's shown on its own (the debug menu's sheet). Elsewhere it goes away by
    // itself once the entitlement is active (ContentView, onboarding's end).
    private let close: (() -> Void)?
    @State private var plan = Plan.yearly
    @State private var isCompact = false
    // Measured: the page's height, the footer's, where Monthly ends (from the top of the content), and the
    // blocks that move.
    @State private var pageHeight: CGFloat = 0
    @State private var footerHeight: CGFloat = 0
    @State private var monthlyBottom: CGFloat = 0
    @State private var benefitsHeight: CGFloat = 0
    @State private var pinLineHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var shieldHeight: CGFloat = 64
    @ScaledMetric(relativeTo: .largeTitle) private var compactShieldHeight: CGFloat = 40

    private static let contentSpace = "paywallContent"

    private var purchases: Purchases { Purchases.shared }

    init(close: (() -> Void)? = nil) {
        self.close = close
    }

    private var isCompactLayout: Bool {
        isCompact && !dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.l) {
                VStack(spacing: Theme.Space.m) {
                    ShieldMark(height: isCompactLayout ? compactShieldHeight : shieldHeight)
                    Text("Instagram, without the endless scroll.")
                        .font(Theme.title)
                        .foregroundStyle(Theme.primary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, Theme.Space.m)
                if !isCompactLayout {
                    benefits()
                    pinLine()
                }
                if purchases.productsFailed, purchases.products.isEmpty {
                    VStack(spacing: Theme.Space.s) {
                        Label("Couldn't load the plans. Check your internet connection and try again.", systemImage: "wifi.exclamationmark")
                            .foregroundStyle(Theme.warning)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Try again") {
                            HomeLog.write("paywall: Try again")
                            Task { await purchases.loadProducts() }
                        }
                        .buttonStyle(SecondaryButtonStyle(isCompact: true))
                        .disabled(purchases.isLoadingProducts)
                    }
                    .padding(Theme.Space.m)
                    .frame(maxWidth: .infinity)
                    .themeCard()
                } else {
                    VStack(spacing: Theme.Space.xs) {
                        ForEach(Plan.allCases, id: \.self) { item in
                            PlanCard(plan: item, product: purchases.products[item.productID], trialDays: purchases.trialDays(for: item),
                                     isSelected: item == plan, isOwned: purchases.isOwned(item),
                                     isUnavailable: item.isSubscription && purchases.isOwned(.lifetime)) {
                                withAnimation(reduceMotion ? nil : .snappy) {
                                    plan = item
                                }
                            }
                            .background {
                                if item == .monthly {
                                    measure({ $0.frame(in: .named(Self.contentSpace)).maxY }, into: $monthlyBottom)
                                }
                            }
                        }
                    }
                }
                if isCompactLayout {
                    benefits()
                    pinLine()
                }
                if dynamicTypeSize.isAccessibilitySize {
                    PaywallFooter(plan: plan)
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.vertical, Theme.Space.m)
            // Room to scroll the last plan clear of the fade.
            .padding(.bottom, Theme.fadeHeight)
            .coordinateSpace(.named(Self.contentSpace))
            .entranceEffect()
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            if !dynamicTypeSize.isAccessibilitySize {
                PaywallFooter(plan: plan)
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.top, Theme.Space.m)
                    .padding(.bottom, Theme.Space.xs)
                    .background(Theme.background)
                    // The plans fade out above the button instead of ending at a hard edge, so a plan under
                    // it reads as "scroll for more" (D2: on the iPhone SE only Yearly's top showed).
                    .background(alignment: .top) {
                        LinearGradient(colors: [Theme.background.opacity(0), Theme.background], startPoint: .top, endPoint: .bottom)
                            .frame(height: Theme.fadeHeight)
                            .offset(y: -Theme.fadeHeight)
                            .allowsHitTesting(false)
                    }
                    .background(measure({ $0.size.height }, into: $footerHeight))
            }
        }
        .background(measure({ $0.size.height }, into: $pageHeight))
        .background(Theme.background.ignoresSafeArea())
        .tint(Theme.accent)
        .sensoryFeedback(.selection, trigger: plan)
        .onChange(of: [pageHeight, footerHeight, monthlyBottom, benefitsHeight, pinLineHeight]) {
            updateCompact()
        }
        .onChange(of: dynamicTypeSize) {
            updateCompact()
        }
        .task {
            HomeLog.write("paywall: shown, entitlement \(purchases.entitlement?.logDescription ?? "unknown")")
            await purchases.loadProducts()
        }
        .onAppear {
            purchases.paywallDidAppear()
        }
        // With lifetime owned, Lifetime is the selected plan (the others can't be chosen).
        .onChange(of: purchases.isOwned(.lifetime), initial: true) { _, ownsLifetime in
            if ownsLifetime {
                plan = .lifetime
            }
        }
        .onDisappear {
            purchases.paywallDidDisappear()
        }
        // An entitlement became active (a purchase, a restore, a StoreKit update): the paywall closes.
        .onChange(of: purchases.activations) {
            HomeLog.write("paywall: closing, entitlement \(purchases.entitlement?.logDescription ?? "unknown")")
            close?()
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
            Text("Protection is off, so Screen Time won't lock the real Instagram anymore. To open it without landing here, delete the Unreel automation. In Shortcuts, tap Automation, swipe left on it and tap Delete.")
        }
    }

    // Whether the regular order would show Monthly's bottom above the fade. In the compact order the
    // regular position is worked out from the same measurements (the moved blocks and the shield's
    // difference), so the choice doesn't flip back and forth; a little slack keeps it from flickering at
    // the edge.
    private func updateCompact() {
        guard !dynamicTypeSize.isAccessibilitySize, pageHeight > 0, footerHeight > 0, monthlyBottom > 0 else {
            if isCompact {
                isCompact = false
            }
            return
        }
        let regularBottom = isCompact
            ? monthlyBottom + (shieldHeight - compactShieldHeight) + benefitsHeight + pinLineHeight + Theme.Space.l * 2
            : monthlyBottom
        let room = pageHeight - footerHeight - Theme.fadeHeight
        let compact = isCompact ? regularBottom > room - Theme.Space.xs : regularBottom > room
        if compact != isCompact {
            isCompact = compact
        }
    }

    // The What changes wording (IntroViews).
    private func benefits() -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            ThemeRow(symbol: "eye.slash.fill", title: Text("Short videos, Explore and suggested posts are hidden."), isPadded: false)
            ThemeRow(symbol: "person.2.fill", title: Text("Your friends' posts and stories stay."), isPadded: false)
            ThemeRow(symbol: "paperplane.fill", title: Text("Messages stay, with their notifications."), isPadded: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(measure({ $0.size.height }, into: $benefitsHeight))
    }

    // The 48-hour rule (copilot-instructions §2.5), said before buying.
    private func pinLine() -> some View {
        Text("Turning protection off or making it less strict needs the PIN, or a 48-hour wait.")
            .font(.footnote)
            .foregroundStyle(Theme.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(measure({ $0.size.height }, into: $pinLineHeight))
    }

    // A size or position, written into the binding when it appears and whenever it changes.
    private func measure(_ value: @escaping (GeometryProxy) -> CGFloat, into binding: Binding<CGFloat>) -> some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear {
                    binding.wrappedValue = value(proxy)
                }
                .onChange(of: value(proxy)) { _, newValue in
                    binding.wrappedValue = newValue
                }
        }
    }
}
