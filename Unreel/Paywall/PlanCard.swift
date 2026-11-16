import StoreKit
import SwiftUI

// One selectable plan on the paywall: our name and description, StoreKit's price (yearly also per
// month), the free trial while the user can still get it. Stacked at accessibility text sizes. D3 (owner,
// 2026-11-10, direction B2): the selection shows by its mark only (no outline), "Best value" is a neutral
// badge (one accent), and the plan's text gets the row's width first.
struct PlanCard: View {
    let plan: Plan
    let product: Product?
    let trialDays: Int?
    let isSelected: Bool
    // The user's own plan: lifetime "You already own this", a running subscription "Current plan".
    var isOwned = false
    // A subscription while lifetime is owned: shown dimmed, can't be chosen.
    var isUnavailable = false
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xs))
                : AnyLayout(HStackLayout(spacing: Theme.Space.m))
            layout {
                HStack(spacing: Theme.Space.m) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isSelected ? Theme.mark : Theme.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                        // Name and badge on one line when they fit, else the badge under the name; always
                        // under it at accessibility sizes (D2 runs: Bulgarian broke "Годишен" mid-word beside
                        // "Най-изгоден" on the iPhone SE).
                        if dynamicTypeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                                name()
                                badge()
                            }
                        } else {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: Theme.Space.xs) {
                                    name()
                                    badge()
                                }
                                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                                    name()
                                    badge()
                                }
                            }
                        }
                        if plan == .lifetime {
                            Text("One payment, yours forever")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondary)
                        } else if plan == .yearly, let product {
                            Text("\((product.price / 12).formatted(product.priceFormatStyle)) per month")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondary)
                        }
                        if isOwned {
                            Label(plan == .lifetime ? LocalizedStringKey("You already own this") : LocalizedStringKey("Current plan"),
                                  systemImage: "checkmark")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.mark)
                        } else if let trialDays {
                            Text("\(trialDays) days free")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.mark)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                // The plan's text gets the width first; the price keeps its own size.
                .layoutPriority(1)
                Spacer(minLength: 0)
                VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: Theme.Space.xxs / 2) {
                    if let product {
                        Text(product.displayPrice)
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.primary)
                        switch plan {
                        case .yearly: Text("per year").font(.footnote).foregroundStyle(Theme.secondary)
                        case .monthly: Text("per month").font(.footnote).foregroundStyle(Theme.secondary)
                        case .lifetime: EmptyView()
                        }
                    } else {
                        ProgressView()
                    }
                }
                .fixedSize()
            }
            .padding(Theme.Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .themeCard()
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isUnavailable)
        .opacity(isUnavailable ? 0.4 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func name() -> some View {
        Group {
            switch plan {
            case .yearly: Text("Yearly")
            case .monthly: Text("Monthly")
            case .lifetime: Text("Lifetime")
            }
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(Theme.primary)
    }

    // Yearly only; one line, never wrapped inside its capsule.
    @ViewBuilder
    private func badge() -> some View {
        if plan == .yearly {
            Text("Best value")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.primary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Theme.Space.xs)
                .padding(.vertical, Theme.Space.xxs)
                .background(Theme.separator, in: Capsule())
        }
    }
}
