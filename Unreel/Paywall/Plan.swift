import Foundation

// The paywall's three plans, in the order shown. Their names and descriptions come from our String
// Catalog (App Store Connect has no Bulgarian), only prices and trial info from StoreKit.
enum Plan: CaseIterable {
    case yearly
    case monthly
    case lifetime

    var productID: String {
        switch self {
        case .yearly: ProductID.yearly
        case .monthly: ProductID.monthly
        case .lifetime: ProductID.lifetime
        }
    }

    var isSubscription: Bool {
        self != .lifetime
    }
}
