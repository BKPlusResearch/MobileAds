@preconcurrency import GoogleMobileAds
import UIKit

extension AdMobHelper {
    // MARK: - Rewarded Interstitial Ad
    
    /// Load a rewarded interstitial ad.
    /// - Parameter adUnitID: The ad unit identifier for rewarded interstitial ads.
    public func loadRewardedInterstitialAd(adUnitID: AdUnitIdentifiable) async throws {
        guard !isRewardedInterstitialLoading, rewardedInterstitialAd == nil else {
            return
        }

        guard GoogleMobileAdsConsentManager.shared.canRequestAds else {
            throw AdMobHelperError.consentNotGranted
        }

        isRewardedInterstitialLoading = true
        // Released on every exit, including the rethrow below. Clearing it only after the
        // do/catch left the flag stuck true after a single failed load, so the guard above
        // then declined every later rewarded interstitial load in the process.
        defer { isRewardedInterstitialLoading = false }
        AdMetricsTracker.shared.trackRequest(adUnit: adUnitID.adUnitIDString, adType: .reward)
        // One screen for request / load / load_fail of this ad: the screen when the load started.
        let requestedAt = Date()
        let requestParams: [String: Any] = ["screen": ScreenTracker.current]
        trackAdLifecycle(format: "reward_inter", state: "request", adUnit: adUnitID.adUnitIDString, params: requestParams)
        initializeSDK()

        do {
            rewardedInterstitialAd = try await RewardedInterstitialAd.load(
                with: adUnitID.adUnitIDString, request: Request())
            rewardedInterstitialAd?.fullScreenContentDelegate = self
            if let ad = rewardedInterstitialAd {
                fullScreenAdUnitIDs[ObjectIdentifier(ad)] = adUnitID.adUnitIDString
            }
            AdMetricsTracker.shared.trackLoaded(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "reward_inter", state: "load", adUnit: adUnitID.adUnitIDString,
                             params: requestParams.merging(["duration_ms": Int(Date().timeIntervalSince(requestedAt) * 1000)]) { $1 })

            // Track ad revenue
            rewardedInterstitialAd?.paidEventHandler = { adValue in
                AdRevenueManager.shared.logRevenue(adType: .reward, adValue: adValue)
            }

            debugPrint("Rewarded interstitial ad loaded successfully")
        } catch {
            debugPrint(
                "Rewarded interstitial ad failed to load with error: \(error.localizedDescription)")
            AdMetricsTracker.shared.trackLoadFailed(adUnit: adUnitID.adUnitIDString)
            trackAdLifecycle(format: "reward_inter", state: "load_fail", adUnit: adUnitID.adUnitIDString,
                             params: requestParams, error: error)
            rewardedInterstitialAd = nil
            throw error
        }
    }
    
    /// Show a rewarded interstitial ad from the specified view controller.
    /// - Parameters:
    ///   - viewController: The view controller to present the ad from.
    ///   - adUnitID: The ad unit identifier for rewarded interstitial ads (used to load if not already loaded).
    ///   - placement: Optional ad position, sent as `placement` on the show_fail / close events.
    ///   - statusCallback: Optional callback to receive ad status events (didPresent, didFailToPresent, didDismiss, didEarnReward).
    ///   - completion: Callback with the reward when the user earns it.
    public func showRewardedInterstitialAd(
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

        guard !isRewardedInterstitialShowing else {
            throw AdMobHelperError.adAlreadyShowing
        }

        // Store callback for status events
        rewardedInterstitialAdStatusCallback = statusCallback

        if rewardedInterstitialAd == nil {
            try await loadRewardedInterstitialAd(adUnitID: adUnitID)
        }

        guard let rewardedInterstitialAd = rewardedInterstitialAd else {
            throw AdMobHelperError.adNotLoaded
        }

        // Skip next app resume ad since rewarded interstitial ad is showing
        skipNextAppResumeUnlessCooldownCovers()

        isRewardedInterstitialShowing = true
        rewardedInterstitialTrackingParams = adTrackingParams(
            adUnit: fullScreenAdUnitIDs[ObjectIdentifier(rewardedInterstitialAd)] ?? adUnitID.adUnitIDString,
            placement: placement
        )
        ScreenTracker.beginFullScreenAd()
        rewardedInterstitialAd.present(from: viewController) {
            let reward = rewardedInterstitialAd.adReward
            debugPrint(
                "Reward received with currency \(reward.amount), amount \(reward.amount.doubleValue)")
            statusCallback?(.didEarnReward)
            completion(reward)
        }
    }
}


