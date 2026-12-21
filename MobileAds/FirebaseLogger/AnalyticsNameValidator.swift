//
//  AnalyticsNameValidator.swift
//  MobileAds
//

import Foundation

/// Validates the event names the pod composes (`ScreenTracker`, `TrackedButton`, pod ad events)
/// against docs/tracking-standard.md. Names an app builds itself and logs through its own
/// tracker are covered by the build-phase lint (scripts/tracking-audit.sh), not here.
///
/// DEBUG: a violation trips `assertionFailure` with the name and the reason.
/// Release: the event is still logged, truncated to `maxLength`.
///
/// Foundation-only and free of `AnalyticsConfig` reads, so scripts/test-analytics-name-validator.sh
/// compiles it on its own.
enum AnalyticsNameValidator {
    static let maxLength = 40
    static let maxScreenLength = 14

    /// Allowed actions. An action is valid when it equals one of these or ends with `_<one of these>`,
    /// which covers `{target}_click`, `aoa_show`, `native_load_fail`.
    static let allowedActions: [String] = [
        "view", "back", "close", "next", "skip", "click",
        "select", "swipe", "toggle", "change", "claim", "unlock",
        "start", "complete", "success", "fail", "cancel",
        "launch", "resume",
        "show", "show_fail",
        "purchase",
        "request", "load", "load_fail"
    ]

    /// Actions that belong to ads only.
    private static let adOnlyActions = ["request", "load", "load_fail"]

    /// The only actions under `{app}_ad_*`, all fired by the pod: request / load / load_fail for every
    /// full-screen format, show_fail / close for rewarded formats. AdMob logs clicks (`ad_click`),
    /// impressions (`ad_impression`) and rewards (`ad_reward`) itself; native and banner are not tracked.
    static let adLifecycleActions: Set<String> = {
        var actions = Set<String>()
        for format in ["aoa", "inter", "reward", "reward_inter"] {
            for state in ["request", "load", "load_fail"] { actions.insert("\(format)_\(state)") }
        }
        for format in ["reward", "reward_inter"] {
            for state in ["show_fail", "close"] { actions.insert("\(format)_\(state)") }
        }
        return actions
    }()
    private static let forbiddenInfixes = ["_click_", "_tap_", "_open_"]

    /// The name to send. Reports a violation in DEBUG; Release truncates to `maxLength`.
    static func validated(appCode: String, screen: String, action: String) -> String {
        let name = joined(appCode: appCode, screen: screen, action: action)
        if let reason = violation(appCode: appCode, screen: screen, action: action) {
            assertionFailure("Invalid analytics event name '\(name)': \(reason)")
        }
        return name.count > maxLength ? String(name.prefix(maxLength)) : name
    }

    /// The first rule the name breaks, or nil when it is valid.
    static func violation(appCode: String, screen: String, action: String) -> String? {
        let name = joined(appCode: appCode, screen: screen, action: action)
        if name.range(of: "^[a-z0-9_]+$", options: .regularExpression) == nil {
            return "only [a-z0-9_] is allowed"
        }
        if screen.count > maxScreenLength {
            return "screen code '\(screen)' is \(screen.count) characters, limit is \(maxScreenLength)"
        }
        if name.count > maxLength {
            return "\(name.count) characters, limit is \(maxLength)"
        }
        if let infix = forbiddenInfixes.first(where: { name.contains($0) }) {
            return "'\(infix)' is not allowed; use {target}_click"
        }
        if screen == "ad" {
            return adViolation(action: action)
        }
        if !matchesAllowedAction(action) {
            return "action '\(action)' is not in the allowed list"
        }
        let isAd = action.hasPrefix("aoa_") || action.hasPrefix("inter_")
        if adOnlyActions.contains(where: { matches(action, $0) }) {
            return "request/load/load_fail belong to {app}_ad_* only"
        }
        if isAd, !["show", "close", "show_fail"].contains(where: { action.hasSuffix("_" + $0) }) {
            return "AOA/inter action must be show, close or show_fail"
        }
        if (matches(action, "show") || matches(action, "show_fail")) && !isAd {
            return "show is only for ads; use view"
        }
        return nil
    }

    /// Why an `{app}_ad_*` action is rejected, or nil when it is one of `adLifecycleActions`.
    private static func adViolation(action: String) -> String? {
        if adLifecycleActions.contains(action) { return nil }
        if action.hasPrefix("native_") || action.hasPrefix("banner_") {
            return "native and banner are not tracked"
        }
        if matches(action, "click") { return "AdMob logs ad_click; do not log ad clicks" }
        if action.hasSuffix("_reward") { return "AdMob logs ad_reward; do not log rewards" }
        if action.hasPrefix("aoa_") || action.hasPrefix("inter_") {
            return "AOA/inter show, close and show_fail are {app}_{screen}_{aoa|inter}_*"
        }
        if matches(action, "show") { return "AdMob logs ad_impression; do not log rewarded show" }
        return "'\(action)' is not an ad lifecycle event"
    }

    private static func joined(appCode: String, screen: String, action: String) -> String {
        "\(appCode)_\(screen)_\(action)"
    }

    private static func matches(_ action: String, _ allowed: String) -> Bool {
        action == allowed || action.hasSuffix("_" + allowed)
    }

    private static func matchesAllowedAction(_ action: String) -> Bool {
        allowedActions.contains { matches(action, $0) }
    }
}
