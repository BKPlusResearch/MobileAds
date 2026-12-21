// Cases for AnalyticsNameValidator.violation(appCode:screen:action:).
// Only `violation` is called: `validated` traps on a bad name at -Onone.
import Foundation

var failures = 0
var cases = 0

func expectValid(_ screen: String, _ action: String, app: String = "ios099", line: Int = #line) {
    cases += 1
    if let reason = AnalyticsNameValidator.violation(appCode: app, screen: screen, action: action) {
        failures += 1
        print("FAIL line \(line): \(app)_\(screen)_\(action) should be valid, got: \(reason)")
    }
}

func expectInvalid(_ screen: String, _ action: String, app: String = "ios099", contains: String, line: Int = #line) {
    cases += 1
    guard let reason = AnalyticsNameValidator.violation(appCode: app, screen: screen, action: action) else {
        failures += 1
        print("FAIL line \(line): \(app)_\(screen)_\(action) should be invalid")
        return
    }
    if !reason.contains(contains) {
        failures += 1
        print("FAIL line \(line): \(app)_\(screen)_\(action) wrong reason: \(reason) (wanted '\(contains)')")
    }
}

// Pod-composed names that must pass.
expectValid("splash", "aoa_show")
expectValid("splash", "aoa_close")
expectValid("home", "aoa_show_fail")
expectValid("create", "inter_show")
expectValid("create", "inter_close")
expectValid("create", "inter_show_fail")
// Every pod ad lifecycle name; the longest is 6+1+2+1+22 = 32 characters.
for format in ["aoa", "inter", "reward", "reward_inter"] {
    for state in ["request", "load", "load_fail"] { expectValid("ad", "\(format)_\(state)") }
}
for format in ["reward", "reward_inter"] {
    for state in ["show_fail", "close"] { expectValid("ad", "\(format)_\(state)") }
}
expectValid("home", "view")
expectValid("home", "create_click")
expectValid("onb1", "next")
expectValid("home", "card_swipe")
expectValid("theme", "lock_toggle")
expectValid("seeall", "sort_change")
expectValid("checkin", "claim")
expectValid("app", "launch")
expectValid("app", "resume")
expectValid("eve_pass", "purchase")
expectValid("iap", "paid_purchase")
expectValid("iap", "purchase_success")
expectValid("fourteen_chars", "view") // 14-character screen
expectValid("create", "start")

// Names that must fail.
expectInvalid("home", "click_close", contains: "_click_")
expectInvalid("home", "tap", contains: "not in the allowed list")
expectInvalid("home", "wiggle", contains: "not in the allowed list")
expectInvalid("home", "open_card_click", contains: "_open_")
expectInvalid("fifteen_chars_x", "view", contains: "limit is 14")
expectInvalid("home", "load", contains: "belong to {app}_ad_")
expectInvalid("home", "reward", contains: "not in the allowed list")
expectInvalid("ad", "native_load_fail", contains: "native and banner are not tracked")
expectInvalid("ad", "banner_load", contains: "native and banner are not tracked")
expectInvalid("ad", "reward_click", contains: "ad_click")
expectInvalid("ad", "aoa_click", contains: "ad_click")
expectInvalid("ad", "reward_reward", contains: "ad_reward")
expectInvalid("ad", "reward_inter_reward", contains: "ad_reward")
expectInvalid("ad", "reward_show", contains: "ad_impression")
expectInvalid("ad", "aoa_show", contains: "{app}_{screen}_{aoa|inter}_*")
expectInvalid("ad", "inter_close", contains: "{app}_{screen}_{aoa|inter}_*")
expectInvalid("ad", "reward_start", contains: "not an ad lifecycle event")
expectInvalid("home", "aoa_start", contains: "AOA/inter action")
expectInvalid("home", "show", contains: "show is only for ads")
expectInvalid("home", "show_fail", contains: "show is only for ads")
expectInvalid("Home", "view", contains: "[a-z0-9_]")
expectInvalid("home", "create-click", contains: "[a-z0-9_]")
expectInvalid("settings", "restore_purchases_help_click", contains: "limit is 40") // 6+1+8+1+28 = 44
expectInvalid("home", "dismiss", contains: "not in the allowed list")

// Boundary: exactly 40 characters passes, 41 fails.
expectValid("fourteen_chars", "aaaaaaaaaaaa_click") // 6+1+14+1+18 = 40
expectInvalid("fourteen_chars", "aaaaaaaaaaaaa_click", contains: "limit is 40") // 41

print("analytics-name-validator tests: \(cases - failures)/\(cases) passed")
exit(failures == 0 ? 0 : 1)
