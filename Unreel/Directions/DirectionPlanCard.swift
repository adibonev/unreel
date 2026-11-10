#if DEBUG
import StoreKit
import SwiftUI

// D2: one plan on the paywall in a direction's style, with PlanCard's content and keys. The selection
// shows by its mark only (no card outlines); "Best value" is a neutral badge (one accent).
struct DirectionPlanCard: View {
    let theme: DirectionTheme
    let plan: Plan
    let product: Product?
    let trialDays: Int?
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: theme.space))
                : AnyLayout(HStackLayout(spacing: theme.space * 2))
            layout {
                HStack(spacing: theme.space * 2) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isSelected ? theme.mark : theme.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: theme.space / 2) {
                        // Name and badge on one line when they fit, else the badge under the name; always
                        // under it at accessibility sizes. Run 42892287362: Bulgarian broke "Годишен" mid-word
                        // beside "Най-изгоден". Run 42903295878: ViewThatFits stacked English even on the Pro
                        // Max, as the row gave this text too little width; it now gets the width first
                        // (layoutPriority below). Run 42906406223: one line alone broke "Годи/шен" on the SE.
                        if dynamicTypeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: theme.space / 2) {
                                name()
                                badge()
                            }
                        } else {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: theme.space) {
                                    name()
                                    badge()
                                }
                                VStack(alignment: .leading, spacing: theme.space / 2) {
                                    name()
                                    badge()
                                }
                            }
                        }
                        if plan == .lifetime {
                            Text("One payment, yours forever")
                                .font(.footnote)
                                .foregroundStyle(theme.secondary)
                        } else if plan == .yearly, let product {
                            Text("\((product.price / 12).formatted(product.priceFormatStyle)) per month")
                                .font(.footnote)
                                .foregroundStyle(theme.secondary)
                        }
                        if let trialDays {
                            Text("\(trialDays) days free")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(theme.mark)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                // The plan's text gets the width first; the price keeps its own size.
                .layoutPriority(1)
                Spacer(minLength: 0)
                VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: theme.space / 4) {
                    if let product {
                        Text(product.displayPrice)
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(theme.primary)
                        switch plan {
                        case .yearly: Text("per year").font(.footnote).foregroundStyle(theme.secondary)
                        case .monthly: Text("per month").font(.footnote).foregroundStyle(theme.secondary)
                        case .lifetime: EmptyView()
                        }
                    } else {
                        ProgressView()
                    }
                }
                .fixedSize()
            }
            .padding(theme.space * 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .directionCard(theme)
            .contentShape(RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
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
        .foregroundStyle(theme.primary)
    }

    // Yearly only; one line, never wrapped inside its capsule.
    @ViewBuilder
    private func badge() -> some View {
        if plan == .yearly {
            Text("Best value")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(theme.primary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, theme.space)
                .padding(.vertical, theme.space / 2)
                .background(theme.separator, in: Capsule())
        }
    }
}
#endif
