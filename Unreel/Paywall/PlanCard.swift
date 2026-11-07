import StoreKit
import SwiftUI

// One selectable plan on the paywall: our name and description, StoreKit's price (yearly also per
// month), the free trial while the user can still get it. Stacked at accessibility text sizes.
struct PlanCard: View {
    let plan: Plan
    let product: Product?
    let trialDays: Int?
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 12))
            layout {
                HStack(spacing: 12) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isSelected ? Color.unreelAccent : Color.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Group {
                                switch plan {
                                case .yearly: Text("Yearly")
                                case .monthly: Text("Monthly")
                                case .lifetime: Text("Lifetime")
                                }
                            }
                            .font(.headline)
                            if plan == .yearly {
                                Text("Best value")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(LinearGradient.unreel, in: Capsule())
                            }
                        }
                        if plan == .lifetime {
                            Text("One payment, yours forever")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else if plan == .yearly, let product {
                            Text("\((product.price / 12).formatted(product.priceFormatStyle)) per month")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        if let trialDays {
                            Text("\(trialDays) days free")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.unreelAccent)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    if let product {
                        Text(product.displayPrice)
                            .font(.headline.monospacedDigit())
                        switch plan {
                        case .yearly: Text("per year").font(.caption).foregroundStyle(.secondary)
                        case .monthly: Text("per month").font(.caption).foregroundStyle(.secondary)
                        case .lifetime: EmptyView()
                        }
                    } else {
                        ProgressView()
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .unreelCard()
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isSelected ? Color.unreelAccent : Color.secondary.opacity(0.2), lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
