//
//  ScreenTracker.swift
//  MobileAds
//

import Foundation

/// Tracks the screen the user is on and logs standard events `{app}_{screen}_{action}`.
///
/// Main-thread only. UIKit: call `enter` in `viewDidAppear` and `leave` in
/// `viewDidDisappear`. SwiftUI: use `.trackedScreen("home")`.
/// The stack lets `current` fall back to the screen underneath when a sheet closes.
public enum ScreenTracker {
    public static let unknownScreen = "unknown"

    private static var stack: [String] = []

    // Full-screen ad bookkeeping. A full-screen ad makes the screens under it disappear and
    // reappear (viewDidDisappear/viewDidAppear, or onDisappear/onAppear). In SwiftUI that is not
    // only the top screen: a tab under an overlay popup gets the pair too. The pair must not
    // empty the stack nor log a second `_view`.
    private static var adActive = false
    /// Screens on the stack when the ad started.
    private static var coveredScreens: Set<String> = []
    /// Covered screens that left during the ad: removed on the next `enter` of another screen,
    /// kept (and the `_view` skipped) if they reappear.
    private static var pendingReappear: Set<String> = []

    /// Top of the stack, or `"unknown"` when no screen has been entered.
    public static var current: String { stack.last ?? unknownScreen }

    /// Pushes `screen` and logs `{app}_{screen}_view`.
    /// The screen that is already on top is not pushed twice (a cancelled UIKit back-swipe calls
    /// `viewDidAppear` again without `viewDidDisappear`), but `_view` is still logged.
    /// The reappearance of a screen covered by a full-screen ad is ignored. Any other `enter`
    /// while leaves are deferred means those screens are gone, so the deferred leaves are applied first.
    public static func enter(_ screen: String) {
        enter(screen, params: nil)
    }

    /// Same as `enter(_:)`, with `params` attached to the `{app}_{screen}_view` event.
    public static func enter(_ screen: String, params: [String: Any]?) {
        assertMainThread()
        if pendingReappear.contains(screen) && stack.contains(screen) {
            pendingReappear.remove(screen)
            return
        }
        applyPendingLeaves()
        if stack.last != screen {
            stack.append(screen)
        }
        log(screen: screen, action: "view", params: params, fromPod: false)
    }

    /// Removes `screen` from the stack: the top entry, or the matching entry when it is
    /// not on top (the last match wins). No-op when absent, and a deferred leave stays deferred:
    /// SwiftUI can repeat a `leave` for a screen that is already gone (a `.task` restarted while a
    /// full-screen ad covers the view), and that must not drop the covered screen.
    /// While a full-screen ad covers `screen`, the removal is deferred until the next `enter`,
    /// `leave` of a screen that was not covered, or ad start, which applies it unless the screen reappears.
    public static func leave(_ screen: String) {
        assertMainThread()
        if adActive && coveredScreens.contains(screen) {
            pendingReappear.insert(screen)
            return
        }
        guard stack.contains(screen) else { return }
        if !pendingReappear.isEmpty && !pendingReappear.contains(screen) {
            applyPendingLeaves()
        }
        if let index = stack.lastIndex(of: screen) {
            stack.remove(at: index)
        }
    }

    /// Logs `{app}_{current}_{action}`.
    public static func track(_ action: String, params: [String: Any]? = nil) {
        assertMainThread()
        log(screen: current, action: action, params: params, fromPod: false)
    }

    /// Logs `{app}_{screen}_{action}`.
    public static func track(screen: String, action: String, params: [String: Any]? = nil) {
        assertMainThread()
        log(screen: screen, action: action, params: params, fromPod: false)
    }

    // MARK: - Internal (pod)

    /// Called right before a full-screen ad is presented.
    /// Leaves still deferred from an earlier ad are applied first.
    static func beginFullScreenAd() {
        applyPendingLeaves()
        coveredScreens = Set(stack)
        adActive = true
    }

    /// Called when a full-screen ad was dismissed or failed to present.
    /// `pendingReappear` stays so a reappearance arriving after this call is still ignored.
    static func endFullScreenAd() {
        adActive = false
    }

    /// Pod-originated event: skipped silently when the app has not adopted `AnalyticsConfig`.
    static func trackFromPod(screen: String, action: String, params: [String: Any]? = nil) {
        log(screen: screen, action: action, params: params, fromPod: true)
    }

    // MARK: - Private

    /// Applies deferred leaves: removes the last occurrence of each pending screen and clears them.
    private static func applyPendingLeaves() {
        guard !pendingReappear.isEmpty else { return }
        let pending = pendingReappear
        pendingReappear = []
        for screen in pending {
            if let index = stack.lastIndex(of: screen) {
                stack.remove(at: index)
            }
        }
    }

    private static func assertMainThread() {
        #if DEBUG
        dispatchPrecondition(condition: .onQueue(.main))
        #endif
    }

    private static func log(screen: String, action: String, params: [String: Any]?, fromPod: Bool) {
        guard let appCode = AnalyticsConfig.appCode, !appCode.isEmpty else {
            if fromPod {
                debugPrint("AnalyticsConfig.appCode is not set; pod event '\(screen)_\(action)' skipped")
            } else {
                assertionFailure("AnalyticsConfig.appCode is not set; standard event '\(screen)_\(action)' dropped")
            }
            return
        }
        #if DEBUG
        // An app event logged while no screen is on the stack would be named `{app}_unknown_{action}`.
        if !fromPod && screen == unknownScreen && action != "view" {
            assertionFailure("Standard event '\(action)' logged while no screen is tracked (screen is 'unknown')")
        }
        #endif
        let name = AnalyticsNameValidator.validated(appCode: appCode, screen: screen, action: action)
        FirebaseLogger.shared.logEvent(name: name, params: params)
    }
}
