import FacebookCore
import Foundation
import StoreKit
import UIKit

// 1.0.1 (owner, 2026-11-20): Meta app events for ad measurement, and nothing else. Meta gets only these:
// the app's activation (install and opens), StartTrial, Subscribe and Purchase, with the plan's product ID,
// price and currency. Never anything from Instagram (no URLs, usernames, page content, browsing). No App
// Tracking Transparency prompt and no IDFA: Info.plist turns off advertiser ID collection and the SDK's
// automatic events (also its own purchase logging, so nothing is counted twice); activateApp is called
// here by hand. Purchases are logged from our purchase success path and from Transaction.updates, once
// per transaction ID.
@MainActor
enum MetaEvents {
    private static let loggedKey = "metaLoggedTransactions"
    // Enough to cover any transaction that could come again; the oldest go first.
    private static let loggedLimit = 50

    // Automatic events and advertiser ID collection are off in Info.plist (FacebookAutoLogAppEventsEnabled,
    // FacebookAdvertiserIDCollectionEnabled); the SDK reads them from there.
    static func start(_ application: UIApplication, launchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
        ApplicationDelegate.shared.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    // On every activation: Meta counts the install from the first one.
    static func activate() {
        AppEvents.shared.activateApp()
        debugLog("activate")
    }

    // A new purchase: a free trial, a paid subscription or Lifetime. Renewals, restores, family sharing
    // and refunds are skipped; a transaction already logged is skipped.
    static func logPurchase(_ transaction: StoreKit.Transaction, product: Product?, source: String) {
        guard transaction.reason == .purchase, transaction.ownershipType == .purchased,
              transaction.revocationDate == nil else { return }
        let id = String(transaction.id)
        var logged = UserDefaults.standard.stringArray(forKey: loggedKey) ?? []
        guard !logged.contains(id) else {
            debugLog("\(transaction.productID) transaction \(id) already logged (\(source))")
            return
        }

        let content: [AppEvents.ParameterName: Any] = [.contentID: transaction.productID]
        switch transaction.productType {
        case .autoRenewable where transaction.offerType == .introductory:
            // Our subscriptions' only introductory offer is the free trial: nothing paid yet.
            AppEvents.shared.logEvent(.startTrial, parameters: content)
            debugLog("StartTrial \(transaction.productID), transaction \(id) (\(source))")
        case .autoRenewable:
            guard case let (amount, currency)? = price(of: transaction, product: product) else {
                debugLog("Subscribe \(transaction.productID) not logged, no price (\(source))")
                return
            }
            var parameters = content
            parameters[.currency] = currency
            AppEvents.shared.logEvent(.subscribe, valueToSum: amount, parameters: parameters)
            debugLog("Subscribe \(transaction.productID) \(amount) \(currency), transaction \(id) (\(source))")
        case .nonConsumable:
            guard case let (amount, currency)? = price(of: transaction, product: product) else {
                debugLog("Purchase \(transaction.productID) not logged, no price (\(source))")
                return
            }
            AppEvents.shared.logPurchase(amount: amount, currency: currency, parameters: content)
            debugLog("Purchase \(transaction.productID) \(amount) \(currency), transaction \(id) (\(source))")
        default:
            return
        }
        logged.append(id)
        UserDefaults.standard.set(Array(logged.suffix(loggedLimit)), forKey: loggedKey)
    }

    // The StoreKit Product's price and currency; the transaction's own when the product isn't loaded
    // (a purchase that arrives through Transaction.updates before the paywall was opened).
    private static func price(of transaction: StoreKit.Transaction, product: Product?) -> (Double, String)? {
        if let product, product.id == transaction.productID {
            return (NSDecimalNumber(decimal: product.price).doubleValue, product.priceFormatStyle.currencyCode)
        }
        guard let price = transaction.price, let currency = transaction.currency?.identifier else { return nil }
        return (NSDecimalNumber(decimal: price).doubleValue, currency)
    }

    // Only in builds with the debug tools (TestFlight), in the URL log.
    private static func debugLog(_ line: String) {
        #if UNREEL_DEBUG_TOOLS
        HomeLog.write("meta: " + line)
        #endif
    }
}
