import Foundation

/// Ad formats the cooldown can hold back. Rewarded formats and paywalls are never blocked.
public enum CooldownAdFormat {
    case interstitial
    case appOpen
}

/// Why an interstitial or app open ad must not be shown right now.
public enum CooldownBlockReason: Equatable {
    /// The app asked to hold ads back until the user completes a first feature.
    case waitingForFirstUse
    /// A paywall is on screen: at least one `AdBlockToken` has not ended.
    case paywallOpen
    /// Another full-screen ad is on screen, or a rewarded ad the user asked for is loading.
    case adShowing
    /// Too soon after the last full-screen ad or paywall. `remaining` is in seconds.
    case coolingDown(remaining: TimeInterval)
}

/// Remote Config keys, identical in every app.
enum FullScreenAdCooldownKey: String, CaseIterable {
    case interCooldown = "inter_cooldown"
    case interAfterAppOpenGap = "inter_after_aoa_gap"
    case interAfterPaywallGap = "inter_after_paywall_gap"
    case appOpenCooldown = "aoa_cooldown"
}

/// Values in force for one check, built from raw Remote Config strings.
struct FullScreenAdCooldownSettings: Equatable {
    static let maximumSeconds: TimeInterval = 3_600

    let interCooldown: TimeInterval
    let interAfterAppOpenGap: TimeInterval
    let interAfterPaywallGap: TimeInterval
    let appOpenCooldown: TimeInterval

    /// `rawValue` returns nil for a key that is not set anywhere.
    init(rawValue: (FullScreenAdCooldownKey) -> String?) {
        interCooldown = Self.seconds(from: rawValue(.interCooldown), default: 60)
        interAfterAppOpenGap = Self.seconds(from: rawValue(.interAfterAppOpenGap), default: 30)
        interAfterPaywallGap = Self.seconds(from: rawValue(.interAfterPaywallGap), default: 30)
        appOpenCooldown = Self.seconds(from: rawValue(.appOpenCooldown), default: 30)
    }

    /// `0` turns a rule off, so a typo such as `60s` must fall back to the default
    /// instead of becoming `0` and making ads denser.
    static func seconds(from raw: String?, default defaultValue: TimeInterval) -> TimeInterval {
        guard let raw,
              let value = Double(raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              value.isFinite, value >= 0 else { return defaultValue }
        return min(value, maximumSeconds)
    }
}

/// Decides whether enough time has passed since the last full-screen ad or paywall.
/// Holds no clock and reads no SDK state: the caller passes both in.
struct FullScreenAdCooldownPolicy {
    enum AdSource: CaseIterable {
        case interstitial
        case rewarded
        case rewardedInterstitial
        case appOpen
    }

    /// The rule that keeps an ad back the longest.
    struct ActiveCooldown: Equatable {
        let key: FullScreenAdCooldownKey
        let seconds: TimeInterval
        let remaining: TimeInterval
    }

    private var adClosedAt: [AdSource: TimeInterval] = [:]

    mutating func recordAdClosed(_ source: AdSource, at time: TimeInterval) {
        adClosedAt[source] = time
    }

    func blockReason(
        for format: CooldownAdFormat,
        settings: FullScreenAdCooldownSettings,
        paywall: AdBlockRegistry.Snapshot,
        isAdShowing: Bool,
        isWaitingForFirstUse: Bool,
        now: TimeInterval
    ) -> CooldownBlockReason? {
        // First, because it is the one reason that also makes preloading pointless.
        if isWaitingForFirstUse { return .waitingForFirstUse }
        if paywall.isBlocking { return .paywallOpen }
        if isAdShowing { return .adShowing }
        return activeCooldown(for: format, settings: settings, paywallClosedAt: paywall.lastEndedAt, now: now)
            .map { .coolingDown(remaining: $0.remaining) }
    }

    /// Each rule counts from the latest close of its own sources; any unexpired rule blocks.
    func activeCooldown(
        for format: CooldownAdFormat,
        settings: FullScreenAdCooldownSettings,
        paywallClosedAt: TimeInterval?,
        now: TimeInterval
    ) -> ActiveCooldown? {
        let rules: [(key: FullScreenAdCooldownKey, seconds: TimeInterval, closedAt: [TimeInterval?])]
        switch format {
        case .interstitial:
            rules = [
                (.interCooldown, settings.interCooldown,
                 [adClosedAt[.interstitial], adClosedAt[.rewarded], adClosedAt[.rewardedInterstitial]]),
                (.interAfterAppOpenGap, settings.interAfterAppOpenGap, [adClosedAt[.appOpen]]),
                (.interAfterPaywallGap, settings.interAfterPaywallGap, [paywallClosedAt])
            ]
        case .appOpen:
            rules = [
                (.appOpenCooldown, settings.appOpenCooldown,
                 AdSource.allCases.map { adClosedAt[$0] } + [paywallClosedAt])
            ]
        }

        return rules.compactMap { rule -> ActiveCooldown? in
            guard let closedAt = rule.closedAt.compactMap({ $0 }).max() else { return nil }
            let elapsed = now - closedAt
            // A clock that went backwards must not block ads for an unknown time.
            guard elapsed >= 0, elapsed < rule.seconds else { return nil }
            return ActiveCooldown(key: rule.key, seconds: rule.seconds, remaining: rule.seconds - elapsed)
        }
        .max { $0.remaining < $1.remaining }
    }
}
