@preconcurrency import GoogleMobileAds
import UIKit

extension AdMobHelper {
    // MARK: - Rewarded Video Ad
    
    /// Load a rewarded video ad.
    /// - Parameter adUnitID: The ad unit identifier for rewarded video ads.
    public func loadRewardedAd(adUnitID: AdUnitIdentifiable, showLoading: Bool = true) async throws {
        guard !isRewardedLoading, rewardedAd == nil else {
            return
        }

        guard GoogleMobileAdsConsentManager.shared.canRequestAds else {
            throw AdMobHelperError.consentNotGranted
        }

        isRewardedLoading = true
        // Released on every exit, including the rethrow below. Clearing it only after the
        // do/catch left the flag stuck true after a single failed load, so the guard above
        // then declined every later rewarded load in the process.
        defer { isRewardedLoading = false }
        AdMetricsTracker.shared.trackRequest(adUnit: adUnitID.adUnitIDString, adType: .reward)
        // One screen for request / load / load_fail of this ad: the screen when the load started.
        let requestedAt = Date()
        let requestParams: [String: Any] = ["screen": ScreenTracker.current]
        trackAdLifecycle(format: "reward", state: "request", adUnit: adUnitID.adUnitIDString, params: requestParams)
        // Show loading view when starting to load ad
        if showLoading {
            showRewardedAdLoadingView()
        }
        initializeSDK()

        do {
            rewardedAd = try await RewardedAd.load(
                with: adUnitID.adUnitIDString, request: Request())
            rewardedAd?.fullScreenContentDelegate = self
            if let ad = rewardedAd {
                fullScreenAdUnitIDs[ObjectIdentifier(ad)] = adUnitID.adUnitIDString
            }
            AdMetricsTracker.shared.trackLoaded(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "reward", state: "load", adUnit: adUnitID.adUnitIDString,
                             params: requestParams.merging(["duration_ms": Int(Date().timeIntervalSince(requestedAt) * 1000)]) { $1 })

            // Track ad revenue
            rewardedAd?.paidEventHandler = { adValue in
                AdRevenueManager.shared.logRevenue(adType: .reward, adValue: adValue)
            }

            debugPrint("Rewarded ad loaded successfully")
        } catch {
            debugPrint("Rewarded ad failed to load with error: \(error.localizedDescription)")
            AdMetricsTracker.shared.trackLoadFailed(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "reward", state: "load_fail", adUnit: adUnitID.adUnitIDString,
                             params: requestParams, error: error)
            rewardedAd = nil
            // Hide loading view when load fails
            if showLoading {
                hideRewardedAdLoadingView()
            }
            throw error
        }
    }
    
    /// Show a rewarded video ad from the specified view controller.
    /// - Parameters:
    ///   - viewController: The view controller to present the ad from.
    ///   - adUnitID: The ad unit identifier for rewarded video ads (used to load if not already loaded).
    ///   - placement: Optional ad position, such as `chat_unlock`, sent as `placement` on the show_fail / close events.
    ///   - statusCallback: Optional callback to receive ad status events (didPresent, didFailToPresent, didDismiss, didEarnReward).
    ///   - completion: Callback with the reward when the user earns it.
    public func showRewardedAd(
        from viewController: UIViewController,
        adUnitID: AdUnitIdentifiable,
        placement: String? = nil,
        statusCallback: ((RewardedAdStatus) -> Void)? = nil,
        completion: @escaping (AdReward) -> Void
    ) async throws {
        // Until this returns or throws, no interstitial or app open ad may take the screen from the
        // ad the user asked for. Once presented, the showing flag takes over.
        pendingRewardRequests += 1
        defer { pendingRewardRequests -= 1 }

        guard !isRewardedShowing else {
            throw AdMobHelperError.adAlreadyShowing
        }

        // Store callback for status events
        rewardedAdStatusCallback = statusCallback

        if rewardedAd == nil {
            try await loadRewardedAd(adUnitID: adUnitID, showLoading: true)
        }

        guard let rewardedAd = rewardedAd else {
            throw AdMobHelperError.adNotLoaded
        }

        // Never present while backgrounded — the ad would render half-presented
        // and its loading overlay would get stuck. Hide the overlay and keep the
        // loaded ad so it can present on the next attempt once foregrounded.
        guard canPresentFullScreenAd else {
            hideRewardedAdLoadingView()
            rewardedAdStatusCallback = nil
            throw AdMobHelperError.appInBackground
        }

        // Loading view should already be showing from loadRewardedAd
        // If not showing, show it now (in case ad was pre-loaded)
        if rewardedAdLoadingView == nil {
            showRewardedAdLoadingView()
        }

        // Skip next app resume ad since rewarded ad is showing
        skipNextAppResumeUnlessCooldownCovers()

        isRewardedShowing = true
        didEarnRewardForCurrentAd = false  // Reset flag before showing
        rewardedTrackingParams = adTrackingParams(
            adUnit: fullScreenAdUnitIDs[ObjectIdentifier(rewardedAd)] ?? adUnitID.adUnitIDString,
            placement: placement
        )
        ScreenTracker.beginFullScreenAd()
        rewardedAd.present(from: viewController) { [weak self] in
            let reward = rewardedAd.adReward
            debugPrint("Reward received with currency \(reward.type), amount \(reward.amount.doubleValue)")
            // Mark that reward was earned
            self?.didEarnRewardForCurrentAd = true
            // Notify that reward was earned
            statusCallback?(.didEarnReward)
            completion(reward)
        }
    }
}


