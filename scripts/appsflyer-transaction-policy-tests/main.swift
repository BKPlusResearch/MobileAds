import Foundation

var failures = 0
func check(_ condition: Bool, _ name: String) {
    print("\(condition ? "ok  " : "FAIL") \(name)")
    if !condition { failures += 1 }
}

let start = Date(timeIntervalSince1970: 1_000_000)

func event(_ source: AppsFlyerTransactionFacts.Source,
           amount: Decimal?,
           after offset: TimeInterval = 60,
           revoked: Bool = false,
           family: Bool = false,
           renewable: Bool = true,
           production: Bool = true,
           sandboxAllowed: Bool = false) -> AppsFlyerTransactionEvent? {
    AppsFlyerTransactionPolicy.event(
        for: AppsFlyerTransactionFacts(id: "1", source: source, purchaseDate: start.addingTimeInterval(offset),
                                       isRevoked: revoked, isFamilyShared: family, isAutoRenewable: renewable,
                                       isProduction: production, amount: amount),
        trackingStart: start, allowsSandboxUpdates: sandboxAllowed)
}

check(event(.purchase, amount: 0) == .startTrial, "free trial bought in app is a trial, not a purchase")
check(event(.purchase, amount: 9.99) == .purchase(revenue: 9.99), "paid purchase carries its revenue")
check(event(.purchase, amount: 4.99, renewable: false) == .purchase(revenue: 4.99), "lifetime purchase carries its revenue")
check(event(.purchase, amount: 9.99, production: false) == .purchase(revenue: 9.99), "sandbox purchase in app is still reported")
check(event(.purchase, amount: 9.99, after: -60) == .purchase(revenue: 9.99), "start date does not apply to a purchase in app")
check(event(.update, amount: 9.99) == .purchase(revenue: 9.99), "renewal or trial conversion is a purchase")
check(event(.update, amount: 0) == .startTrial, "trial approved through Ask to Buy is a trial")
check(event(.update, amount: 0, renewable: false) == nil, "free non-subscription reports nothing")
check(event(.update, amount: nil) == nil, "unknown amount reports nothing")
check(event(.update, amount: 9.99, revoked: true) == nil, "refund reports nothing")
check(event(.update, amount: 9.99, family: true) == nil, "family-shared copy reports nothing")
check(event(.update, amount: 9.99, after: -60) == nil, "transaction from before this install reports nothing")
check(event(.update, amount: 9.99, production: false) == nil, "sandbox renewal reports nothing in release")
check(event(.update, amount: 9.99, production: false, sandboxAllowed: true) == .purchase(revenue: 9.99), "sandbox renewal is reported in debug")

let suite = "appsflyer-policy-tests-\(ProcessInfo.processInfo.processIdentifier)"
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }
let ledger = AppsFlyerTransactionLedger(defaults: defaults)
check(ledger.trackingStart(now: start) == start, "first call sets the start date")
check(ledger.trackingStart(now: start.addingTimeInterval(99)) == start, "start date never moves")
check(ledger.claim("a"), "first claim succeeds")
check(!ledger.claim("a"), "second claim of the same transaction fails")
check(!AppsFlyerTransactionLedger(defaults: defaults).claim("a"), "claims survive a relaunch")
for index in 0..<AppsFlyerTransactionLedger.capacity - 1 { _ = ledger.claim("n\(index)") }
check(!ledger.claim("a"), "a full ledger still knows its oldest entry")
_ = ledger.claim("overflow")
check(ledger.claim("a"), "the oldest entry is the one dropped past capacity")

defaults.removePersistentDomain(forName: suite)
print(failures == 0 ? "ALL PASSED" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
