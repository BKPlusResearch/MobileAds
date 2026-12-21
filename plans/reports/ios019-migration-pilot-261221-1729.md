# ios019 pilot migration (2026-12-21)

Branch `feat/tracking-standard` in `ios019-color-page`, uncommitted. Built against local `../../MobileAds` (2.3.0); originals of Podfile/Podfile.lock in the session scratchpad (`ios019-podbackup/`, pinned tag `2.0.5`). Not releasable until a pod tag exists.

## Done
- Rename map `ios019-event-rename-map-261221-1627.md` applied; `TrackingEvent` holds fixed-screen names, `_view` and multi-screen buttons go through `ScreenTracker` (`.trackedScreen`, `AppAnalytics.enterScreen/trackOnScreen`).
- Deviation from the map: Continue and Delete live on the work screen, so `work_continue_click`, `work_delete_click` (map had `my_work_*`). New screen codes not in the map: `work`, `create`, `placeholder`; `tutorial` covers play and done.
- Removed `AdTracking.swift`, `ios019_ad_lifecycle`, `ios019_ad_revenue`, every `AppAnalytics.ad` call. AdsManager passes `placement:` (AOA, rewarded) and `toScreen:` (inter).
- IAP: `paywall_buy_click`, `iap_purchase_success` + exactly one of trial/intro/paid with `value`, `currency`, `offer_kind`, `screen=paywall`; `error_code` replaces `reason`. Dedupe keys of success/trial keep the old names.
- Firebase gate (`configureFirebase`, `FIREBASE_ANALYTICS_COLLECTION_ENABLED=false`), `appCode`, `Tracking Lint` pre-build phase (`"${SRCROOT}/.."` so the plan at repo root is checked), 17 Remote Config keys marked, `docs/event-tracking.md` rewritten.
- Project regenerated with `xcodegen` (pbxproj IDs churned); xcodegen deleted the shared scheme, restored from git.

## Pod fixes found by the pilot (MobileAds `ScreenTracker`)
1. `leave` of a screen not on the stack applied the deferred leave of the covered screen. SwiftUI re-ran a `.task` during an interstitial and left `splash` again: `home` was dropped and `home_view` logged twice. Now a no-op (matches the doc comment).
2. Only the top screen was protected during an ad. A rewarded ad from the `unlock_popup` overlay also made `home` (under it) disappear/reappear: `home_view` logged at ad close and `home` pushed above the popup. Now every screen on the stack at ad start is protected. Spec paragraph updated.
App side: splash is left in `onChange(of: splashing)` instead of the restarting `.task`.

## Evidence
- Lint on ios019: `SUMMARY events=58 errors=0 warnings=0 skipped_files=2 disabled_lines=19 estimate=207`, exit 0; also inside `xcodebuild` (BUILD SUCCEEDED). Baseline was 97 errors.
- Pod tests after the fixes: tracking-audit 49/49, validator 62/62.
- Simulator (iOS 27.0), console `🔥`/`[Analytics]`, after both fixes:
  - Fresh install: `splash_view`, `language_view`, `language_apply_click`, `onb1..3_view/next`, `onb_collection_view/select`, `tutorial_view`, `tutorial_start`, `paywall_view` (`source=tutorial`, `trigger=onboarding`), `paywall_plan_click`, `paywall_close`, `home_view`, `notification_perm_success`.
  - Cold start: `ad_aoa_request`, `ad_aoa_load`, `splash_aoa_show`, `splash_aoa_close` (`placement=splash`), `home_view`.
  - Tab inter: `tab_select`, `ad_inter_request/load` (`screen=home`, `duration_ms`), `home_inter_show/close` (`to_screen=collections`), `collections_view`; no second `home_view`.
  - Rewarded: `home_locked_picture_click`, `unlock_popup_view`, `unlock_popup_watch_click`, `ad_reward_request/load` (`screen=unlock_popup`), `ad_reward_close` (`placement=locked_picture`), `unlock_popup_unlock`, `puzzle_view`; no stray `home_view`.
  - Puzzle: `puzzle_color_select`, `puzzle_fit_click`, `puzzle_tool_success`, `puzzle_back`. Paywall from PRO: `home_pro_click`, `paywall_view` (`source=home`, `trigger=pro_button`). Launch paywall purchase cancelled at the Apple Account sheet: `iap_purchase_cancel` (`source=splash`, `trigger=cold_start`, `screen=paywall`).
  - No assertion, no `unknown` screen.
- Not driven: purchase success/trial (no sandbox account), restore, tool popup (free quota not exhausted), share/save/replay, settings, notifications click, AOA resume.

## Needs a decision or follow-up
- Pod tag, then pin ios019 (and ios002) to it; the lint script for `:path` pods was copied into `ios/Pods/MobileAds/scripts/` (git-ignored) to build.
- `xcodegen generate` deletes the committed shared scheme; project.yml has no scheme section.
- Monet dashboards on old names; revenue per placement/unit is gone (decided).
- Release 500-cap gate (BigQuery distinct names) not run.
