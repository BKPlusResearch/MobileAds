//
//  AppsFlyerManager.swift
//  MobileAds — `MobileAds/AppsFlyer` subspec
//
//  Install attribution, sessions, OneLink deep links, `af_ad_view` with ad revenue from
//  `AdRevenueManager`, and `af_start_trial` / `af_purchase` for the transactions
//  `EntitlementService` handles. Present only when the host's Podfile includes the subspec.
//

import UIKit
import StoreKit
import AppTrackingTransparency
import AppsFlyerLib

@available(iOS 15.0, *)
@MainActor
public final class AppsFlyerManager {

    public static let shared = AppsFlyerManager()

    /// Upper bound on how long a session waits for the ATT answer, so a prompt that is
    /// never shown or never answered cannot hold attribution back.
    private static let attWaitTimeout: TimeInterval = 60

    private var isConfigured = false
    private var isSessionReady = false
    private var didStartThisCycle = false
    private var attTimedOut = false
    private var isDebug = false
    private let linkReceiver = AppsFlyerLinkReceiver()
    private let ledger = AppsFlyerTransactionLedger(defaults: .standard)

    private init() {}

    // MARK: - Callbacks

    /// Called on the main actor when a OneLink opens the app, and on the first launch after
    /// an install that came from one. Set it before `configure`: a link that launched the
    /// app is resolved right after.
    public var onDeepLink: ((AttributionDeepLink) -> Void)? {
        didSet { AppsFlyerLib.shared().deepLinkDelegate = onDeepLink == nil ? nil : linkReceiver }
    }

    /// Called on the main actor with the install's attribution (`af_status`, `media_source`,
    /// `campaign`…). Set it before `configure`.
    public var onConversionData: ((Result<[String: Any], Error>) -> Void)? {
        didSet { AppsFlyerLib.shared().delegate = onConversionData == nil ? nil : linkReceiver }
    }

    // MARK: - Setup

    /// Call once from `application(_:didFinishLaunchingWithOptions:)`.
    ///
    /// Sessions start once the ATT prompt has been answered (or `attWaitTimeout` passed),
    /// so a first-install session carries the IDFA when the user grants it. The host keeps
    /// requesting ATT exactly as before; this only waits for the answer.
    ///
    /// - Parameters:
    ///   - devKey: AppsFlyer dev key.
    ///   - appleAppID: Numeric App Store ID, without the `id` prefix.
    ///   - launchOptions: Forwarded so a cold-launch Universal Link is attributed.
    ///   - debug: Verbose SDK logging. Defaults to `true` in DEBUG builds only.
    public func configure(devKey: String,
                          appleAppID: String,
                          launchOptions: [UIApplication.LaunchOptionsKey: Any]?,
                          debug: Bool = AppsFlyerManager.isDebugBuild) {
        guard !isConfigured else { return }
        isConfigured = true
        isDebug = debug
        // Fixes the start date now, so the first update to arrive is not older than it.
        _ = ledger.trackingStart()

        let appsFlyer = AppsFlyerLib.shared()
        appsFlyer.initialize(devKey: devKey, appId: appleAppID)
        appsFlyer.isDebug = debug
        // Sends the consent string the UMP form stored, which Google requires with events
        // from EU users. Must be set before `start()`.
        appsFlyer.enableTCFDataCollection(true)
        appsFlyer.handleLaunchOptions(launchOptions)

        // Fires once per foreground cycle; `start()` must be called inside it.
        appsFlyer.registerSessionReadyListener { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.isSessionReady = true
                self.didStartThisCycle = false
                self.startIfReady()
            }
        }

        let center = NotificationCenter.default
        // Dismissing the ATT prompt makes the app active again; that is the answer arriving.
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.startIfReady() }
        }
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.isSessionReady = false }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.attWaitTimeout) { [weak self] in
            MainActor.assumeIsolated {
                self?.attTimedOut = true
                self?.startIfReady()
            }
        }

        EntitlementTransactionObservers.add(self)
        AdRevenueObservers.add(self)
    }

    // MARK: - Links

    /// Forward from `application(_:open:options:)` or `scene(_:openURLContexts:)`.
    public func handleOpen(_ url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) {
        guard isConfigured else { return }
        AppsFlyerLib.shared().handleOpen(url, options: options)
    }

    /// Forward from `application(_:continue:restorationHandler:)` or `scene(_:continue:)`.
    public func handleUserActivity(_ userActivity: NSUserActivity) {
        guard isConfigured else { return }
        AppsFlyerLib.shared().continue(userActivity, restorationHandler: nil)
    }

    /// Forward from SwiftUI `.onOpenURL`, which receives Universal Links and custom-scheme
    /// URLs alike.
    public func handleOnOpenURL(_ url: URL) {
        guard isConfigured else { return }
        AppsFlyerLib.shared().handleUniversalLink(url)
    }

    // MARK: - Events

    /// The AppsFlyer install ID, for linking other tools' data to this install.
    public var appsFlyerUID: String {
        AppsFlyerLib.shared().getAppsFlyerUID()
    }

    /// Logs a custom or standard AppsFlyer in-app event.
    public func logEvent(_ name: String, values: [String: Any]? = nil) {
        guard isConfigured else { return }
        AppsFlyerLib.shared().logEvent(name, withValues: values)
    }

    public nonisolated static var isDebugBuild: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    private func startIfReady() {
        let attAnswered = ATTrackingManager.trackingAuthorizationStatus != .notDetermined
        guard isSessionReady, !didStartThisCycle, attAnswered || attTimedOut else { return }
        didStartThisCycle = true
        AppsFlyerLib.shared().start()
    }
}

// MARK: - Purchases

@available(iOS 15.0, *)
extension AppsFlyerManager: EntitlementTransactionObserver {

    func entitlementService(didPurchase transaction: Transaction, product: Product) async {
        report(transaction,
               source: .purchase,
               amount: EntitlementPricing.chargedPrice(transaction, product: product),
               currency: product.priceFormatStyle.currencyCode)
    }

    /// Renewals, trials converting to paid, Ask to Buy approvals and offer codes. StoreKit
    /// delivers these while the app runs, so one that happened while it was closed is
    /// reported on the next launch.
    func entitlementService(didReceiveUpdate transaction: Transaction) async {
        var amount = transaction.price
        var currency: String?
        if #available(iOS 16.0, *) {
            currency = transaction.currency?.identifier
        } else {
            currency = transaction.currencyCode
        }
        if amount == nil || currency == nil {
            var product = EntitlementService.shared.products[transaction.productID]
            if product == nil {
                product = try? await Product.products(for: [transaction.productID]).first
            }
            // Both from the same place: an amount is meaningless in another currency.
            amount = product.map { EntitlementPricing.chargedPrice(transaction, product: $0) }
            currency = product?.priceFormatStyle.currencyCode
        }
        report(transaction, source: .update, amount: amount, currency: currency)
    }

    private func report(_ transaction: Transaction,
                        source: AppsFlyerTransactionFacts.Source,
                        amount: Decimal?,
                        currency: String?) {
        let isProduction: Bool
        if #available(iOS 16.0, *) {
            isProduction = transaction.environment == .production
        } else {
            isProduction = transaction.environmentStringRepresentation == "Production"
        }
        let facts = AppsFlyerTransactionFacts(
            id: String(transaction.id),
            source: source,
            purchaseDate: transaction.purchaseDate,
            isRevoked: transaction.revocationDate != nil,
            isFamilyShared: transaction.ownershipType == .familyShared,
            isAutoRenewable: transaction.productType == .autoRenewable,
            isProduction: isProduction,
            amount: amount
        )
        guard let event = AppsFlyerTransactionPolicy.event(for: facts,
                                                           trackingStart: ledger.trackingStart(),
                                                           allowsSandboxUpdates: isDebug),
              ledger.claim(facts.id) else { return }

        var values: [String: Any] = [
            AFEventParamContentId: transaction.productID,
            AFEventParamOrderId: facts.id
        ]
        if let currency { values[AFEventParamCurrency] = currency }
        switch event {
        case .startTrial:
            logEvent(AFEventStartTrial, values: values)
        case .purchase(let revenue):
            values[AFEventParamRevenue] = NSDecimalNumber(decimal: revenue)
            logEvent(AFEventPurchase, values: values)
        }
    }
}

// MARK: - Ad revenue

@available(iOS 15.0, *)
extension AppsFlyerManager: AdRevenueObserver {

    /// `af_ad_view` with revenue for every AdMob paid event — the AppsFlyer counterpart of
    /// the Facebook `AD_IMPRESSION` event `AdRevenueManager` logs at the same moment.
    /// Registered only by `configure`, so reaching here means the SDK is initialized.
    nonisolated func adRevenueManager(didLogRevenue revenue: Double, currency: String, adType: AdType) {
        AppsFlyerLib.shared().logEvent(AFEventAdView, withValues: [
            AFEventParamRevenue: revenue,
            AFEventParamCurrency: currency,
            "af_adrev_ad_type": adType.rawValue
        ])
    }
}
