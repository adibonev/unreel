import Foundation
import Observation
import StoreKit

// Phase 6c: StoreKit 2, no RevenueCat. The entitlement from Transaction.currentEntitlements at launch,
// on every foreground, after a purchase or restore, on Transaction.updates (renewals, refunds, Ask to
// Buy approvals) and a minute after the subscription's expiry; only verified transactions count.
// Without one, Unreel shows only the paywall and protection is off (Protection.entitlementDidChange):
// the real Instagram is never locked.
@MainActor
@Observable
final class Purchases {
    // Shown under the paywall's button.
    enum Notice {
        case pending
        case failed
        case nothingToRestore
    }

    static let shared = Purchases()

    private static let entitlementKey = "entitlement"
    private static let endedNoticeKey = "entitlementEndedNotice"

    // Nil until known: nothing cached yet and the first check isn't done (a few ms).
    private(set) var entitlement: Entitlement?
    private(set) var products: [String: Product] = [:]
    private(set) var isLoadingProducts = false
    private(set) var productsFailed = false
    // Per subscription group: false once the trial was used. Nil until StoreKit answers, and it stays nil
    // if it doesn't (the plans didn't load): the paywall then shows no trial wording, never a guess.
    private(set) var isTrialEligible: Bool?
    private(set) var isPurchasing = false
    private(set) var isRestoring = false
    var notice: Notice?
    // An entitlement ended: the paywall tells once how to remove the automation.
    private(set) var isEndedNoticeShown: Bool
    // StoreKit answered this launch; until then the entitlement is the App Group's cache, which never
    // resets the streak.
    @ObservationIgnored private(set) var hasStoreKitAnswer = false

    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var expiryCheck: Task<Void, Never>?

    var isEntitled: Bool? {
        entitlement?.isActive
    }

    // Debug menu (until Phase 7).
    var debugLine: String {
        "Entitlement: " + (entitlement?.logDescription ?? "unknown")
    }

    private init() {
        if let data = Penalty.defaults?.data(forKey: Self.entitlementKey) {
            entitlement = try? JSONDecoder().decode(Entitlement.self, from: data)
        }
        isEndedNoticeShown = Penalty.defaults?.bool(forKey: Self.endedNoticeKey) == true
        HomeLog.write("entitlement: \(entitlement?.logDescription ?? "unknown") (cached)")
        updates = Task {
            for await result in StoreKit.Transaction.updates {
                switch result {
                case .verified(let transaction):
                    HomeLog.write("purchase: update for \(transaction.productID)" + (transaction.revocationDate == nil ? "" : ", revoked"))
                    await transaction.finish()
                case .unverified(let transaction, let error):
                    HomeLog.write("purchase: update for \(transaction.productID) failed verification (\(error))")
                }
                await refresh("update")
            }
        }
        Task {
            await refresh("launch")
        }
    }

    func refresh(_ reason: String) async {
        var owned: [Entitlement.Owned] = []
        for await result in StoreKit.Transaction.currentEntitlements {
            switch result {
            case .verified(let transaction):
                owned.append(await Self.owned(transaction))
            case .unverified(let transaction, let error):
                HomeLog.write("entitlement: \(transaction.productID) failed verification (\(error)), ignored")
            }
        }
        update(Entitlement.decide(owned, now: .now), reason: reason)
    }

    // On every paywall appearance: the products once, the trial eligibility every time.
    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        if products.count < ProductID.all.count {
            productsFailed = false
            do {
                let loaded = try await Product.products(for: ProductID.all)
                products = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
                productsFailed = products.count < ProductID.all.count
                HomeLog.write("paywall: \(loaded.count) of \(ProductID.all.count) products loaded")
            } catch {
                productsFailed = true
                HomeLog.write("paywall: products failed to load: \(error)")
            }
        }
        if let subscription = products[ProductID.yearly]?.subscription {
            isTrialEligible = await subscription.isEligibleForIntroOffer
            HomeLog.write("paywall: trial " + (isTrialEligible == true ? "available" : "already used"))
        }
        isLoadingProducts = false
    }

    // The free trial's length, when this plan has one and the user hasn't used it. Every bit of trial
    // wording on the paywall (button, badge, price line) comes from here.
    func trialDays(for plan: Plan) -> Int? {
        guard let offer = products[plan.productID]?.subscription?.introductoryOffer else { return nil }
        return Self.trialDays(isEligible: isTrialEligible, isFreeTrial: offer.paymentMode == .freeTrial,
                              unit: offer.period.unit, value: offer.period.value)
    }

    // Only when StoreKit said eligible: not known (nil) shows the plain plan, like a used trial.
    nonisolated static func trialDays(isEligible: Bool?, isFreeTrial: Bool, unit: Product.SubscriptionPeriod.Unit, value: Int) -> Int? {
        guard isEligible == true, isFreeTrial else { return nil }
        return switch unit {
        case .day: value
        case .week: value * 7
        case .month: value * 30
        case .year: value * 365
        @unknown default: nil
        }
    }

    // The view passes SwiftUI's purchase action (it knows the scene to show the sheet in).
    func purchase(_ plan: Plan, using purchase: (Product) async throws -> Product.PurchaseResult) async {
        guard let product = products[plan.productID], !isPurchasing, !isRestoring else { return }
        isPurchasing = true
        notice = nil
        HomeLog.write("purchase: \(plan) started" + (plan.isSubscription ? (trialDays(for: plan) == nil ? ", no trial" : ", free trial") : ""))
        do {
            switch try await purchase(product) {
            case .success(.verified(let transaction)):
                await transaction.finish()
                HomeLog.write("purchase: \(plan) verified (\(transaction.environment.rawValue))")
                await refresh("purchase")
            case .success(.unverified(_, let error)):
                HomeLog.write("purchase: \(plan) failed verification (\(error))")
                notice = .failed
            case .userCancelled:
                HomeLog.write("purchase: \(plan) cancelled")
            case .pending:
                HomeLog.write("purchase: \(plan) pending (Ask to Buy)")
                notice = .pending
            @unknown default:
                HomeLog.write("purchase: \(plan) unknown result")
                notice = .failed
            }
        } catch StoreKitError.userCancelled {
            HomeLog.write("purchase: \(plan) cancelled")
        } catch {
            HomeLog.write("purchase: \(plan) failed: \(error)")
            notice = .failed
        }
        isPurchasing = false
    }

    func restore() async {
        guard !isPurchasing, !isRestoring else { return }
        isRestoring = true
        notice = nil
        HomeLog.write("restore: started")
        do {
            try await AppStore.sync()
            await refresh("restore")
            HomeLog.write("restore: done, entitlement \(entitlement?.logDescription ?? "unknown")")
            if entitlement?.isActive != true {
                notice = .nothingToRestore
            }
        } catch StoreKitError.userCancelled {
            HomeLog.write("restore: cancelled")
        } catch {
            HomeLog.write("restore: failed: \(error)")
            notice = .failed
        }
        isRestoring = false
    }

    func dismissEndedNotice() {
        isEndedNoticeShown = false
        Penalty.defaults?.removeObject(forKey: Self.endedNoticeKey)
    }

    private func update(_ newEntitlement: Entitlement, reason: String) {
        let old = entitlement
        let isFirstAnswer = !hasStoreKitAnswer
        hasStoreKitAnswer = true
        if newEntitlement != old {
            entitlement = newEntitlement
            Penalty.defaults?.set(try? JSONEncoder().encode(newEntitlement), forKey: Self.entitlementKey)
            HomeLog.write("entitlement: \(newEntitlement.logDescription) (\(reason))")
        }
        scheduleExpiryCheck()
        guard old?.isActive != newEntitlement.isActive else {
            // StoreKit confirmed the cache: protection looks again (the streak waits for this answer).
            if isFirstAnswer {
                Protection.shared.entitlementDidChange()
            }
            return
        }
        if old?.isActive == true {
            isEndedNoticeShown = true
            Penalty.defaults?.set(true, forKey: Self.endedNoticeKey)
            HomeLog.write("entitlement: ended, protection off")
        } else if newEntitlement.isActive, isEndedNoticeShown {
            dismissEndedNotice()
        }
        Protection.shared.entitlementDidChange()
    }

    // A minute after the expiry: a renewal has arrived by then (sandbox: a monthly renews every 5 min).
    private func scheduleExpiryCheck() {
        expiryCheck?.cancel()
        guard case let .subscription(_, expiresAt?, _)? = entitlement, expiresAt > .now else { return }
        expiryCheck = Task {
            try? await Task.sleep(for: .seconds(expiresAt.timeIntervalSinceNow + 60))
            guard !Task.isCancelled else { return }
            await refresh("expiry")
        }
    }

    private static func owned(_ transaction: StoreKit.Transaction) async -> Entitlement.Owned {
        var isInGracePeriod = false
        if #available(iOS 17.2, *), let status = await transaction.subscriptionStatus {
            isInGracePeriod = status.state == .inGracePeriod
        }
        return Entitlement.Owned(productID: transaction.productID, expiresAt: transaction.expirationDate,
                                 revokedAt: transaction.revocationDate, isTrial: transaction.offerType == .introductory,
                                 isInGracePeriod: isInGracePeriod)
    }
}
