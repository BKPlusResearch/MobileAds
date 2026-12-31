import FirebaseCore
import FirebaseRemoteConfig
import Foundation
@preconcurrency import GoogleMobileAds

// MARK: - Full-screen ad cooldown

extension AdMobHelper {
    /// Turns the cooldown on for this app. Without this call the pod shows ads as it always did.
    ///
    /// Closing times are recorded before this call too, so its position in the launch sequence
    /// does not matter. See `docs/full-screen-ad-cooldown.md` for the rules and Remote Config keys.
    public func enableCooldown() {
        isCooldownEnabled = true
    }

    /// Whether the cooldown allows this format now. Always true when the cooldown is off.
    ///
    /// Ask before loading, so no ad is requested only to be held back. `showInterstitialAd` and
    /// `showAppOpenAd` check again on their own.
    public func canShow(_ format: CooldownAdFormat) -> Bool {
        guard let reason = cooldownBlockReason(format) else { return true }
        logCooldownBlock(format, reason: reason)
        return false
    }

    /// Why the cooldown holds this format back, or nil when it may be shown.
    public func cooldownBlockReason(_ format: CooldownAdFormat) -> CooldownBlockReason? {
        guard isCooldownEnabled else { return nil }
        return cooldownPolicy.blockReason(
            for: format,
            settings: Self.cooldownSettings(),
            paywall: adBlockRegistry.snapshot,
            isAdShowing: isAnotherFullScreenAdActive,
            isWaitingForFirstUse: firstUseHold.isActive,
            now: Self.monotonicSeconds()
        )
    }

    /// Blocks interstitial and app open ads until the returned token ends.
    /// Keep the token for as long as the paywall is on screen and call `end()` when it closes.
    public func beginBlocking() -> AdBlockToken {
        adBlockRegistry.begin()
    }

    /// Blocks interstitial and app open ads until `markFirstUse()`, which may have been called in an
    /// earlier launch. The hold lasts for this launch only: call it at every launch it should cover,
    /// before the first ad is loaded. Works only together with `enableCooldown()`.
    public func holdAdsUntilFirstUse() {
        firstUseHold.begin()
    }

    /// The user completed a feature. Stored, so ads are never held for a first use again.
    public func markFirstUse() {
        firstUseHold.complete()
    }
}

// MARK: - Internals

extension AdMobHelper {
    /// Showing an interstitial or rewarded ad used to skip the next resume ad, however late the user
    /// came back. The app open cooldown replaces that only while it really applies.
    func skipNextAppResumeUnlessCooldownCovers() {
        if isCooldownEnabled, Self.cooldownSettings().appOpenCooldown > 0 {
            didWithholdResumeSkip = true
            return
        }
        didWithholdResumeSkip = false
        shouldSkipNextAppResume = true
    }

    /// Remote Config can set `aoa_cooldown` to 0 while the ad is on screen, so decide again on close.
    func restoreResumeSkipIfCooldownStopped() {
        guard didWithholdResumeSkip else { return }
        skipNextAppResumeUnlessCooldownCovers()
        didWithholdResumeSkip = false
    }

    /// Matched by type, not by identity with the stored ad: `clearAllAds` drops those references
    /// while an ad may still be on screen.
    func cooldownSource(of ad: FullScreenPresentingAd) -> FullScreenAdCooldownPolicy.AdSource? {
        switch ad {
        case is InterstitialAd: return .interstitial
        case is RewardedAd: return .rewarded
        case is RewardedInterstitialAd: return .rewardedInterstitial
        case is AppOpenAd: return .appOpen
        default: return nil
        }
    }

    func logCooldownBlock(_ format: CooldownAdFormat, reason: CooldownBlockReason) {
        var message = "AdMobHelper cooldown: blocked \(format), reason=\(reason)"
        if case .coolingDown = reason,
           let cooldown = cooldownPolicy.activeCooldown(
               for: format,
               settings: Self.cooldownSettings(),
               paywallClosedAt: adBlockRegistry.snapshot.lastEndedAt,
               now: Self.monotonicSeconds()
           ) {
            message += ", \(cooldown.key.rawValue)=\(cooldown.seconds)"
        }
        debugPrint(message)
    }

    /// Seconds from a clock that keeps running while the device sleeps and ignores changes to the
    /// system time. `ProcessInfo.systemUptime` stops during sleep.
    nonisolated static func monotonicSeconds() -> TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000
    }

    /// Read on every check so a newly activated value applies at once.
    private static func cooldownSettings() -> FullScreenAdCooldownSettings {
        // `RemoteConfig.remoteConfig()` crashes before Firebase is configured.
        guard FirebaseApp.app() != nil else {
            return FullScreenAdCooldownSettings { _ in nil }
        }
        let remoteConfig = RemoteConfig.remoteConfig()
        return FullScreenAdCooldownSettings { key in
            let value = remoteConfig.configValue(forKey: key.rawValue)
            return value.source == .static ? nil : value.stringValue
        }
    }

    private var isAnotherFullScreenAdActive: Bool {
        // `is*Showing` is still true inside the callback of the ad that just closed or failed.
        (isInterstitialShowing && finishingAdSource != .interstitial)
            || (isRewardedShowing && finishingAdSource != .rewarded)
            || (isRewardedInterstitialShowing && finishingAdSource != .rewardedInterstitial)
            || (isAppOpenShowing && finishingAdSource != .appOpen)
            || pendingRewardRequests > 0
    }
}
