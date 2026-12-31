@preconcurrency import GoogleMobileAds
import UIKit

extension AdMobHelper {
    // MARK: - Interstitial Ad
    
    /// Load an interstitial ad.
    /// - Parameters:
    ///   - adUnitID: The ad unit identifier for interstitial ads.
    ///   - shouldShowLoadingView: Whether to show loading view during ad load. Default is true.
    public func loadInterstitialAd(
        adUnitID: AdUnitIdentifiable,
        shouldShowLoadingView: Bool = true
    ) async throws {
        guard !isInterstitialLoading, interstitialAd == nil else {
            return
        }

        guard GoogleMobileAdsConsentManager.shared.canRequestAds else {
            throw AdMobHelperError.consentNotGranted
        }

        isInterstitialLoading = true
        // Released on every exit, including the rethrow below. Clearing it only after the
        // do/catch left the flag stuck true after a single failed load, so the guard above
        // then declined every later interstitial in the process — including the fallback
        // unit callers request straight after a highfloor failure.
        defer { isInterstitialLoading = false }
        AdMetricsTracker.shared.trackRequest(adUnit: adUnitID.adUnitIDString, adType: .interstitial)
        // One screen for request / load / load_fail of this ad: the screen when the load started.
        let requestedAt = Date()
        let requestParams: [String: Any] = ["screen": ScreenTracker.current]
        trackAdLifecycle(format: "inter", state: "request", adUnit: adUnitID.adUnitIDString, params: requestParams)
        // Show loading view when starting to load ad (if enabled)
        if shouldShowLoadingView {
            showInterstitialAdLoadingView()
        }
        initializeSDK()

        do {
            interstitialAd = try await InterstitialAd.load(
                with: adUnitID.adUnitIDString, request: Request())
            interstitialAd?.fullScreenContentDelegate = self
            if let ad = interstitialAd {
                fullScreenAdUnitIDs[ObjectIdentifier(ad)] = adUnitID.adUnitIDString
            }
            AdMetricsTracker.shared.trackLoaded(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "inter", state: "load", adUnit: adUnitID.adUnitIDString,
                             params: requestParams.merging(["duration_ms": Int(Date().timeIntervalSince(requestedAt) * 1000)]) { $1 })

            // Track ad revenue
            interstitialAd?.paidEventHandler = { adValue in
                AdRevenueManager.shared.logRevenue(adType: .interstitial, adValue: adValue)
            }

            debugPrint("Interstitial ad loaded successfully")
        } catch {
            debugPrint("Interstitial ad failed to load with error: \(error.localizedDescription)")
            AdMetricsTracker.shared.trackLoadFailed(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "inter", state: "load_fail", adUnit: adUnitID.adUnitIDString,
                             params: requestParams, error: error)
            interstitialAd = nil
            // Hide loading view when load fails
            hideInterstitialAdLoadingView()
            throw error
        }
    }
    
    /// Show an interstitial ad from the specified view controller.
    /// - Parameters:
    ///   - viewController: The view controller to present the ad from.
    ///   - shouldShowLoadingView: Whether to show loading view if not already showing. Default is true.
    ///   - toScreen: Optional destination screen code, sent as `to_screen` on the show / close / show_fail events.
    ///   - statusCallback: Optional callback to receive ad status events (didPresent, didFailToPresent, didDismiss).
    /// - Throws: `AdMobHelperError.blockedByCooldown` when the cooldown holds the ad back; the ad stays loaded.
    public func showInterstitialAd(
        from viewController: UIViewController,
        shouldShowLoadingView: Bool = true,
        toScreen: String? = nil,
        statusCallback: ((InterstitialAdStatus) -> Void)? = nil
    ) throws {
        guard !isInterstitialShowing else {
            throw AdMobHelperError.adAlreadyShowing
        }

        guard let interstitialAd = interstitialAd else {
            throw AdMobHelperError.adNotLoaded
        }

        // Never present while backgrounded — the ad would render half-presented
        // and its loading overlay would get stuck. Hide the overlay and keep the
        // loaded ad so it can present on the next attempt once foregrounded.
        guard canPresentFullScreenAd else {
            hideInterstitialAdLoadingView()
            throw AdMobHelperError.appInBackground
        }

        if let reason = cooldownBlockReason(.interstitial) {
            logCooldownBlock(.interstitial, reason: reason)
            hideInterstitialAdLoadingView()
            throw AdMobHelperError.blockedByCooldown
        }

        // Store callback for status events
        interstitialAdStatusCallback = statusCallback

        // Loading view should already be showing from loadInterstitialAd
        // If not showing, show it now (in case ad was pre-loaded) only if enabled
        if shouldShowLoadingView && interstitialAdLoadingView == nil {
            showInterstitialAdLoadingView()
        }

        // Skip next app resume ad since interstitial is showing
        skipNextAppResumeUnlessCooldownCovers()

        isInterstitialShowing = true
        // Captured before `present` so a synchronous show_fail carries the screen too, and
        // close reports the same screen even if navigation changed while the ad was up.
        interstitialTrackingScreen = ScreenTracker.current
        interstitialTrackingParams = toScreen.map { ["to_screen": $0] }
        ScreenTracker.beginFullScreenAd()
        interstitialAd.present(from: viewController)
    }
}


