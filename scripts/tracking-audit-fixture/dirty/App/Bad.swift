import Foundation

// "ios099_commented_tap" is inside a comment and must not be reported
enum Bad {
    static let prefix = "app099_home_view"
    static let charset = "ios099_Home_view"
    static let long = "ios099_home_this_is_a_very_long_name_view"
    static let tapSuffix = "ios099_home_tap"
    static let infix = "ios099_home_click_close"
    static let unknownAction = "ios099_home_wiggle"
    static let loadOutsideAd = "ios099_home_load"
    static let aoaAction = "ios099_home_aoa_start"
    static let showOutsideAd = "ios099_home_show"
    static let composed = "ios099_\(Bad.self)_view"
    static let appAdRequest = "ios099_ad_aoa_request"
    static let appAdClick = "ios099_ad_reward_click"
    static let homeReward = "ios099_home_reward"

    static func run() {
        let params = Params(source: "unknown")
        Analytics.setAnalyticsCollectionEnabled(true)
        FirebaseApp.configure()
        ScreenTracker.enter("averyveryverylongscreen")
        ScreenTracker.track("tapped")
        TrackedButton("a_really_long_target_name") { } label: { }
    }

    // tracking-lint:disable:next remote config key
    static let disabledNext = "ios099_native_warning"
    // tracking-lint:disable:next
    static let markerNoReason = "ios099_banner_chooseletter"
    static let disabledThis = "ios099_native_edit" // tracking-lint:disable:this remote config key
    // tracking-lint:disable:next fixture
    static func logged() { Analytics.logEvent("ios099_home_wiggle", parameters: nil) }
}
