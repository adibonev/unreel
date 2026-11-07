import Foundation
import Testing
@testable import Unreel

// Phase 6c: who gets Unreel, from the user's purchases (as StoreKit's verified transactions have them)
// at an injected time: lifetime, an active subscription, one in its trial, expired, refunded.
struct EntitlementTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func days(_ count: Double) -> Date {
        now.addingTimeInterval(count * 86_400)
    }

    @Test func nothingBought() {
        #expect(Entitlement.decide([], now: now) == .none)
    }

    @Test func lifetime() {
        let owned = [Entitlement.Owned(productID: ProductID.lifetime)]
        #expect(Entitlement.decide(owned, now: now) == .lifetime)
    }

    @Test func activeSubscription() {
        let owned = [Entitlement.Owned(productID: ProductID.yearly, expiresAt: days(200))]
        #expect(Entitlement.decide(owned, now: now) == .subscription(productID: ProductID.yearly, expiresAt: days(200), isTrial: false))
    }

    @Test func inTrial() {
        let owned = [Entitlement.Owned(productID: ProductID.monthly, expiresAt: days(5), isTrial: true)]
        #expect(Entitlement.decide(owned, now: now) == .subscription(productID: ProductID.monthly, expiresAt: days(5), isTrial: true))
    }

    @Test func expired() {
        let trialOver = Entitlement.Owned(productID: ProductID.monthly, expiresAt: days(-1), isTrial: true)
        #expect(Entitlement.decide([trialOver], now: now) == .none)
        // The very second it ends.
        let endsNow = Entitlement.Owned(productID: ProductID.yearly, expiresAt: now)
        #expect(Entitlement.decide([endsNow], now: now) == .none)
    }

    // A billing problem: Apple keeps it active for the grace period after the expiry.
    @Test func gracePeriod() {
        let owned = [Entitlement.Owned(productID: ProductID.monthly, expiresAt: days(-2), isInGracePeriod: true)]
        #expect(Entitlement.decide(owned, now: now).isActive)
    }

    @Test func revoked() {
        let refundedLifetime = Entitlement.Owned(productID: ProductID.lifetime, revokedAt: days(-1))
        #expect(Entitlement.decide([refundedLifetime], now: now) == .none)
        let refundedSubscription = Entitlement.Owned(productID: ProductID.yearly, expiresAt: days(300), revokedAt: days(-1))
        #expect(Entitlement.decide([refundedSubscription], now: now) == .none)
    }

    @Test func lifetimeWinsOverSubscription() {
        let owned = [
            Entitlement.Owned(productID: ProductID.yearly, expiresAt: days(30)),
            Entitlement.Owned(productID: ProductID.lifetime),
        ]
        #expect(Entitlement.decide(owned, now: now) == .lifetime)
    }

    // A refunded subscription doesn't hide one that's still active.
    @Test func latestActiveSubscriptionCounts() {
        let owned = [
            Entitlement.Owned(productID: ProductID.yearly, expiresAt: days(300), revokedAt: days(-3)),
            Entitlement.Owned(productID: ProductID.monthly, expiresAt: days(10)),
            Entitlement.Owned(productID: ProductID.monthly, expiresAt: days(-20)),
        ]
        #expect(Entitlement.decide(owned, now: now) == .subscription(productID: ProductID.monthly, expiresAt: days(10), isTrial: false))
    }

    // The App Group cache an offline launch starts from.
    @Test func cacheRoundTrip() throws {
        for entitlement in [Entitlement.none, .lifetime, .subscription(productID: ProductID.yearly, expiresAt: days(7), isTrial: true)] {
            let data = try JSONEncoder().encode(entitlement)
            #expect(try JSONDecoder().decode(Entitlement.self, from: data) == entitlement)
        }
    }
}
