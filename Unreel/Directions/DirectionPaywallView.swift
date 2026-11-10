#if DEBUG
import SwiftUI

// D2: the paywall in one direction's style, with PaywallView's content and String Catalog keys: the
// shield, the headline, the three benefits, the 48-hour line, the plans (prices and the trial from
// StoreKit, as in the real one), the main button, its terms and the links. Nothing is bought here.
//
// B2 on short heights (owner, 2026-11-10): Yearly and Monthly, with their prices, must show above the
// button without scrolling at default text sizes. Where the regular order can't do that (the iPhone SE,
// any short screen; measured, not by model), the shield gets smaller and the benefits and the 48-hour
// line move below the plans. Nothing is removed; taller phones keep the regular order, and at
// accessibility sizes the page scrolls as usual.
struct DirectionPaywallView: View {
    let theme: DirectionTheme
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
    @ScaledMetric(relativeTo: .largeTitle) private var shieldHeight: CGFloat = 64
    @ScaledMetric(relativeTo: .largeTitle) private var compactShieldHeight: CGFloat = 40
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 24

    private static let contentSpace = "d2PaywallContent"

    private var purchases: Purchases { Purchases.shared }

    private var fadeHeight: CGFloat {
        theme.space * 5
    }

    private var isCompactLayout: Bool {
        isCompact && !dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        ScrollView {
            VStack(spacing: theme.space * 3) {
                VStack(spacing: theme.space * 2) {
                    DirectionShield(theme: theme, height: isCompactLayout ? compactShieldHeight : shieldHeight)
                    Text("Instagram, without Reels.")
                        .font(theme.title)
                        .foregroundStyle(theme.primary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, theme.space * 2)
                if !isCompactLayout {
                    benefits()
                    pinLine()
                }
                VStack(spacing: theme.space) {
                    ForEach(Plan.allCases, id: \.self) { item in
                        DirectionPlanCard(theme: theme, plan: item, product: purchases.products[item.productID],
                                          trialDays: purchases.trialDays(for: item), isSelected: item == plan) {
                            plan = item
                        }
                        .background {
                            if item == .monthly {
                                measure({ $0.frame(in: .named(Self.contentSpace)).maxY }, into: $monthlyBottom)
                            }
                        }
                    }
                }
                if isCompactLayout {
                    benefits()
                    pinLine()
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
            .coordinateSpace(.named(Self.contentSpace))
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
                    .background(measure({ $0.size.height }, into: $footerHeight))
            }
        }
        .background(measure({ $0.size.height }, into: $pageHeight))
        .background(theme.background.ignoresSafeArea())
        .tint(theme.accent)
        .onChange(of: [pageHeight, footerHeight, monthlyBottom, benefitsHeight, pinLineHeight]) {
            updateCompact()
        }
        .onChange(of: dynamicTypeSize) {
            updateCompact()
        }
        .task {
            await purchases.loadProducts()
        }
    }

    // Whether the regular order would show Monthly's bottom above the fade. In the compact order the
    // regular position is worked out from the same measurements (the moved blocks and the shield's
    // difference), so the choice doesn't flip back and forth; a point of slack keeps it from flickering at
    // the edge.
    private func updateCompact() {
        guard theme.compactsOnShortHeights, !dynamicTypeSize.isAccessibilitySize,
              pageHeight > 0, footerHeight > 0, monthlyBottom > 0 else {
            if isCompact {
                isCompact = false
            }
            return
        }
        let regularBottom = isCompact
            ? monthlyBottom + (shieldHeight - compactShieldHeight) + benefitsHeight + pinLineHeight + theme.space * 6
            : monthlyBottom
        let room = pageHeight - footerHeight - fadeHeight
        let compact = isCompact ? regularBottom > room - theme.space : regularBottom > room
        if compact != isCompact {
            isCompact = compact
        }
    }

    private func benefits() -> some View {
        VStack(alignment: .leading, spacing: theme.space * 2) {
            benefit("eye.slash.fill", "Reels, Explore and suggested posts are hidden.")
            benefit("person.2.fill", "Your friends' posts and stories stay.")
            benefit("paperplane.fill", "Messages stay, with their notifications.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(measure({ $0.size.height }, into: $benefitsHeight))
    }

    private func pinLine() -> some View {
        Text("Turning protection off or making it less strict needs the PIN, or waits 48 hours.")
            .font(.footnote)
            .foregroundStyle(theme.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(measure({ $0.size.height }, into: $pinLineHeight))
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
#endif
