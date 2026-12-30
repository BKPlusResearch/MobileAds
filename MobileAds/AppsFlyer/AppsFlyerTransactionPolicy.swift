import Foundation

/// The facts about a StoreKit transaction that decide what AppsFlyer is told.
/// Plain values, so the rules can be tested without StoreKit or the AppsFlyer SDK.
struct AppsFlyerTransactionFacts {
    enum Source {
        /// The user just bought it through `EntitlementService.purchase(_:)`.
        case purchase
        /// It arrived through `Transaction.updates`: a renewal, a trial converting to paid,
        /// an Ask to Buy approval, an offer code, a refund, a purchase on another device.
        case update
    }

    let id: String
    let source: Source
    let purchaseDate: Date
    let isRevoked: Bool
    let isFamilyShared: Bool
    let isAutoRenewable: Bool
    /// Bought with real money, as opposed to sandbox, TestFlight or Xcode.
    let isProduction: Bool
    /// What was charged; `nil` when it cannot be determined.
    let amount: Decimal?
}

enum AppsFlyerTransactionEvent: Equatable {
    case startTrial
    case purchase(revenue: Decimal)
}

enum AppsFlyerTransactionPolicy {

    /// - Parameters:
    ///   - trackingStart: When this install began reporting updates. Older transactions
    ///     belong to an earlier install or app version and are not reported again.
    ///   - allowsSandboxUpdates: Sandbox subscriptions renew every few minutes (daily on
    ///     TestFlight), so outside debug they would book revenue nobody paid.
    static func event(for facts: AppsFlyerTransactionFacts,
                      trackingStart: Date,
                      allowsSandboxUpdates: Bool) -> AppsFlyerTransactionEvent? {
        guard !facts.isRevoked, !facts.isFamilyShared, let amount = facts.amount else { return nil }

        if facts.source == .update {
            guard facts.purchaseDate >= trackingStart else { return nil }
            guard facts.isProduction || allowsSandboxUpdates else { return nil }
        }

        if amount > 0 { return .purchase(revenue: amount) }
        // A free subscription period is a trial. Anything else that is free earned nothing.
        return facts.isAutoRenewable ? .startTrial : nil
    }
}

/// Remembers which transactions this install has reported, so that one StoreKit delivers
/// again (an unfinished consumable, for example) is reported once.
struct AppsFlyerTransactionLedger {

    static let capacity = 200
    private static let reportedKey = "mobileads.appsflyer.reportedTransactions"
    private static let startKey = "mobileads.appsflyer.trackingStart"

    let defaults: UserDefaults

    /// Set by the first call and constant afterwards.
    func trackingStart(now: Date = Date()) -> Date {
        if let stored = defaults.object(forKey: Self.startKey) as? Date { return stored }
        defaults.set(now, forKey: Self.startKey)
        return now
    }

    /// `true` the first time `id` is claimed, `false` after that.
    func claim(_ id: String) -> Bool {
        var reported = defaults.stringArray(forKey: Self.reportedKey) ?? []
        guard !reported.contains(id) else { return false }
        reported.append(id)
        defaults.set(Array(reported.suffix(Self.capacity)), forKey: Self.reportedKey)
        return true
    }
}
