import Foundation

// Phase 6c: what the user owns, decided from their verified StoreKit transactions (see Purchases).
// Lifetime or an active subscription (in its free trial or its billing grace period too) unlocks
// Unreel; an expired or refunded one doesn't. Kept in the App Group, so an offline launch knows it at once.
enum Entitlement: Codable, Equatable {
    case none
    case lifetime
    case subscription(productID: String, expiresAt: Date?, isTrial: Bool)

    // One purchase as its transaction has it; no expiry = a one-time purchase (lifetime).
    struct Owned: Equatable {
        var productID: String
        var expiresAt: Date?
        var revokedAt: Date?
        var isTrial = false
        var isInGracePeriod = false
    }

    var isActive: Bool {
        self != .none
    }

    // Lifetime first; else the subscription that runs longest.
    static func decide(_ owned: [Owned], now: Date) -> Entitlement {
        let kept = owned.filter { $0.revokedAt == nil }
        if kept.contains(where: { $0.expiresAt == nil }) {
            return .lifetime
        }
        let active = kept.filter { $0.isInGracePeriod || ($0.expiresAt ?? .distantPast) > now }
        guard let latest = active.max(by: { ($0.expiresAt ?? .distantPast) < ($1.expiresAt ?? .distantPast) }) else {
            return .none
        }
        return .subscription(productID: latest.productID, expiresAt: latest.expiresAt, isTrial: latest.isTrial)
    }

    // For the URL log and the debug menu; no personal data.
    var logDescription: String {
        switch self {
        case .none:
            return "none"
        case .lifetime:
            return "lifetime"
        case let .subscription(productID, expiresAt, isTrial):
            let plan = productID.split(separator: ".").last.map(String.init) ?? productID
            let until = expiresAt.map { $0.formatted(.dateTime.month().day().hour().minute()) } ?? "?"
            return "\(plan) (\(isTrial ? "trial" : "paid")) until \(until)"
        }
    }
}
