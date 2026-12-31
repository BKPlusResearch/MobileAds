@preconcurrency import GoogleMobileAds
import UIKit

extension AdMobHelper {
    // MARK: - App Open Ad
    
    /// Check if app open ad was loaded less than timeout interval ago.
    private func wasLoadTimeLessThanNHoursAgo(timeoutInterval: TimeInterval) -> Bool {
        if let loadTime = appOpenLoadTime {
            return Date().timeIntervalSince(loadTime) < timeoutInterval
        }
        return false
    }

    /// Check if app open ad is available and not expired.
    private func isAppOpenAdAvailable() -> Bool {
        return appOpenAd != nil
        && wasLoadTimeLessThanNHoursAgo(timeoutInterval: appOpenTimeoutInterval)
    }

    /// Load an app open ad.
    /// - Parameters:
    ///   - adUnitID: The ad unit identifier for app open ads.
    ///   - shouldShowLoadingView: Whether to show loading view during ad load. Default is true.
    public func loadAppOpenAd(
        adUnitID: AdUnitIdentifiable,
        shouldShowLoadingView: Bool = true
    ) async throws {
        // Do not load if another fullscreen ad is already showing
        guard !isInterstitialShowing, !isRewardedShowing, !isRewardedInterstitialShowing else {
            debugPrint("AdMobHelper: Skipping app open ad load — another fullscreen ad is showing.")
            return
        }
        // Do not load ad if there is an unused ad or one is already loading.
        if isAppOpenLoading || isAppOpenAdAvailable() {
            return
        }

        guard GoogleMobileAdsConsentManager.shared.canRequestAds else {
            throw AdMobHelperError.consentNotGranted
        }

        isAppOpenLoading = true
        // Released on every exit, including the rethrow below. Clearing it only after the
        // do/catch left the flag stuck true after a single failed load, and the guard
        // above then returned without requesting anything for the rest of the process —
        // killing the fallback unit and every later app open ad, splash and resume alike.
        defer { isAppOpenLoading = false }
        AdMetricsTracker.shared.trackRequest(adUnit: adUnitID.adUnitIDString, adType: .appOpen)
        // One screen for request / load / load_fail of this ad: the screen when the load started.
        let requestedAt = Date()
        let requestParams: [String: Any] = ["screen": ScreenTracker.current]
        trackAdLifecycle(format: "aoa", state: "request", adUnit: adUnitID.adUnitIDString, params: requestParams)
        // Show loading view when starting to load ad (if enabled)
        if shouldShowLoadingView {
            showAppOpenAdLoadingView()
        }
        initializeSDK()

        do {
            appOpenAd = try await AppOpenAd.load(
                with: adUnitID.adUnitIDString, request: Request())
            appOpenAd?.fullScreenContentDelegate = self
            appOpenLoadTime = Date()
            if let ad = appOpenAd {
                fullScreenAdUnitIDs[ObjectIdentifier(ad)] = adUnitID.adUnitIDString
            }
            AdMetricsTracker.shared.trackLoaded(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "aoa", state: "load", adUnit: adUnitID.adUnitIDString,
                             params: requestParams.merging(["duration_ms": Int(Date().timeIntervalSince(requestedAt) * 1000)]) { $1 })

            // Track ad revenue
            appOpenAd?.paidEventHandler = { adValue in
                AdRevenueManager.shared.logRevenue(adType: .appOpen, adValue: adValue)
            }

            debugPrint("App open ad loaded successfully")
            // Hide loading view when load completes successfully
            // Keep it showing if we're about to show the ad immediately
        } catch {
            debugPrint("App open ad failed to load with error: \(error.localizedDescription)")
            AdMetricsTracker.shared.trackLoadFailed(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "aoa", state: "load_fail", adUnit: adUnitID.adUnitIDString,
                             params: requestParams, error: error)
            appOpenAd = nil
            appOpenLoadTime = nil
            // Hide loading view when load fails
            hideAppOpenAdLoadingView()
            throw error
        }
    }

    /// Show an app open ad if available.
    ///
    /// `statusCallback` always reports a terminal event, exactly once:
    /// `.didDismiss` if the ad was presented and the user closed it,
    /// `.didFailToPresent` on every path that does not end in a presented ad.
    /// A presented ad also reports the non-terminal `.didPresent` and
    /// `.willDismiss` on the way there, so a caller awaiting the end must switch
    /// on the case rather than resume on any call.
    ///
    /// That is the contract `showInterstitialAd` already holds by throwing on
    /// each of its own refusals; this one used to return silently instead, which
    /// left a caller that awaits the callback — a splash screen gated on the ad,
    /// for instance — waiting for an event that would never arrive.
    ///
    /// - Parameters:
    ///   - viewController: The view controller to present the ad from (can be nil for app open).
    ///   - shouldShowLoadingView: Whether to show the loading overlay if it is not already up.
    ///     Pass `false` when the caller is already displaying its own loading UI, such as a splash.
    ///   - placement: Optional placement (`splash` or `resume`), sent as `placement` on the show / close / show_fail events.
    ///   - statusCallback: Callback receiving ad status events (didPresent, didFailToPresent, willDismiss, didDismiss).
    public func showAppOpenAd(
        from viewController: UIViewController? = nil,
        shouldShowLoadingView: Bool = true,
        placement: String? = nil,
        statusCallback: ((AppOpenAdStatus) -> Void)? = nil
    ) {
        // If the app open ad is already showing, do not show the ad again.
        if isAppOpenShowing {
            debugPrint("App open ad is already showing.")
            statusCallback?(.didFailToPresent)
            return
        }

        // If any other ad type is showing, skip app open ad
        if isInterstitialShowing {
            debugPrint("Interstitial ad is showing, skipping app open ad.")
            statusCallback?(.didFailToPresent)
            return
        }

        if isRewardedShowing {
            debugPrint("Rewarded ad is showing, skipping app open ad.")
            statusCallback?(.didFailToPresent)
            return
        }

        if isRewardedInterstitialShowing {
            debugPrint("Rewarded interstitial ad is showing, skipping app open ad.")
            statusCallback?(.didFailToPresent)
            return
        }

        // If the app open ad is not available yet, return false.
        if !isAppOpenAdAvailable() {
            debugPrint("App open ad is not ready yet.")
            statusCallback?(.didFailToPresent)
            return
        }

        // Never present while backgrounded — the ad would render half-presented
        // and its loading overlay would get stuck. Hide the overlay, report the
        // failure, and keep the loaded ad for the next foreground attempt.
        guard canPresentFullScreenAd else {
            debugPrint("App is backgrounded, skipping app open ad.")
            hideAppOpenAdLoadingView()
            statusCallback?(.didFailToPresent)
            return
        }

        // `isAppOpenAdAvailable()` above already read this, so a nil here means
        // it was cleared in between. Reported rather than dropped, for the same
        // reason as every branch above.
        guard let appOpenAd else {
            debugPrint("App open ad went away before it could be presented.")
            statusCallback?(.didFailToPresent)
            return
        }

        // Same contract as the branches above: keep the ad, report once.
        if let reason = cooldownBlockReason(.appOpen) {
            logCooldownBlock(.appOpen, reason: reason)
            hideAppOpenAdLoadingView()
            statusCallback?(.didFailToPresent)
            return
        }

        // Store callback for status events
        appOpenAdStatusCallback = statusCallback

        // Loading view should already be showing from loadAppOpenAd
        // Show loading view if enabled and not already showing
        if shouldShowLoadingView && appOpenAdLoadingView == nil {
            showAppOpenAdLoadingView()
        }

        // Before `present`, not after — the same order `showInterstitialAd`
        // uses, and for the same reason. GMA can deliver
        // `didFailToPresentFullScreenContentWithError` synchronously from inside
        // `present` for a validation failure; the delegate clears this flag, and
        // setting it afterwards would put it back. Nothing else resets it, so a
        // single such failure would latch it true and make every later app open
        // take the "already showing" early return for the rest of the process.
        isAppOpenShowing = true
        // Captured before `present` so a synchronous show_fail carries the screen too, and
        // close reports the same screen even if navigation changed while the ad was up.
        appOpenTrackingScreen = ScreenTracker.current
        appOpenTrackingParams = placement.map { ["placement": $0] }
        ScreenTracker.beginFullScreenAd()
        appOpenAd.present(from: viewController)
    }
}


