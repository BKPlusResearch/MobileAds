# ios019 — old → new event name map (draft for approval)

Repo `ios019-color-page` (clean, branch default). Pod pinned to MobileAds **2.0.5**; public API since then is additive (ScreenTracker, AnalyticsConfig, receipt offerKind, `placement:`/`toScreen:` params), so the bump should not break existing calls.

Lint today: `SUMMARY events=91 errors=97 estimate=107`, exit 1. Breakdown: 37 in `docs/event-tracking.md`, 34 in `AppAnalytics.swift`, 20 Remote Config keys in `AdRemoteConfig.swift`, 5 `source: "unknown"`, 1 `FirebaseApp.configure()`.

## Screen codes (≤14)

`splash`, `language`, `onb1`–`onb3`, `onb_collection` (choose collection), `tutorial`, `home`, `collections`, `collection` (detail), `my_work`, `settings`, `paywall`, `unlock_popup`, `tool_popup`, `puzzle` (coloring screen), `done`, `rating` (popup). Non-screen codes: `iap`, `notification`, `photo_perm`, `tab`.

## Structural changes (beyond renames)

- `_view` events go through `.trackedScreen(...)` / `ScreenTracker.enter` (replaces the app's `trackScreen` modifier) so the pod knows the current screen for AOA/inter names.
- Delete `AdTracking.swift`, `AppAnalytics.ad(...)`, `ios019_ad_lifecycle`, `ios019_ad_revenue`. AdsManager passes `placement:` to `showAppOpenAd`/`showRewardedAd` and `toScreen:` to `showInterstitialAd`. Phases `cache_hit`, `skipped_cooldown`, `impression`, `click`, `reward_earned`, `closed_early` are gone (AdMob logs impression/click/reward; the other three have no standard name).
- Paywall: param `placement` → `source` (origin screen code); the old placement value moves to app param `trigger` (`cold_start`, `out_of_hint`…) so nothing is lost.
- IAP: success also emits `iap_trial_start|intro_purchase|paid_purchase` from the receipt's offer kind, with `value`/`currency`; every purchase event carries `screen`; failures send `error_code` (the existing fixed `reason` codes).
- Firebase gate: `FirebaseLogger.configureFirebase()`, `FIREBASE_ANALYTICS_COLLECTION_ENABLED = NO` in `project.yml`, `AnalyticsConfig.appCode = "ios019"`, lint Run Script in `project.yml`.
- 20 Remote Config keys (`ios019_aoa_splash`, `ios019_native_*`, `ios019_inter_*`, `ios019_reward_*`, `ios019_banner_draw`) get `// tracking-lint:disable:next remote config key`.
- 5 `source: "unknown"` defaults replaced by real origin screens.

## Map

| Old | New | Note |
|---|---|---|
| `splash_view` | `splash_view` | via ScreenTracker |
| `language_view` | `language_view` | |
| `language_apply` | `language_apply_click` | |
| `onboarding_view` (step) | `onb1_view` / `onb2_view` / `onb3_view` | spec §3 numbering |
| `onboarding_next` (step) | `onb1_next` / `onb2_next` / `onb3_next` | |
| `choose_collection_view` | `onb_collection_view` | `choose_collection` is 17 chars |
| `choose_collection_select` | `onb_collection_select` | |
| `tutorial_start`, `tutorial_complete` | unchanged | + new `tutorial_view` |
| `home_view`, `collections_view`, `my_work_view`, `settings_view`, `done_view` | unchanged | via ScreenTracker |
| `tab_select` | unchanged | `from_tab`, `to_tab` |
| `pro_click` (source=tab) | `{screen}_pro_click` | home/collections/my_work/settings; 4 names, `TrackedButton("pro")` |
| `paywall_view` | `paywall_view` | `source` + `trigger` |
| `plan_select` | `paywall_plan_click` | |
| `purchase_cta` | `paywall_buy_click` | `cta` param kept |
| `trial_start` | `iap_trial_start` | |
| — | `iap_intro_purchase`, `iap_paid_purchase` | new, spec §5 |
| `purchase_success` | `iap_purchase_success` | |
| `purchase_failed` | `iap_purchase_fail` | `error_code` |
| `purchase_cancel` | `iap_purchase_cancel` | |
| `purchase_pending` | `iap_approval_start` | Ask to Buy; no standard name |
| `restore_click` | `paywall_restore_click` / `settings_restore_click` | |
| `restore_success` / `restore_failed` / `restore_cancel` | `iap_restore_success` / `iap_restore_fail` / `iap_restore_cancel` | |
| `paywall_close` | unchanged | |
| `legal_click` (document) | `{screen}_legal_click` | paywall, settings; `document` param kept |
| `locked_picture_click` | `{screen}_locked_picture_click` | home/collection/my_work (≤38 chars) |
| `unlock_view` | `unlock_popup_view` | |
| `unlock_watch_ad` | `unlock_popup_watch_click` | |
| `unlock_reward` | `unlock_popup_unlock` | spec action `unlock` |
| `unlock_early_close` | `unlock_popup_early_close` | |
| `unlock_ad_failed` | `unlock_popup_fail` | `reason` kept |
| `unlock_upgrade` | `unlock_popup_upgrade_click` | |
| `unlock_close` | `unlock_popup_close` | |
| `tool_popup_view` | unchanged | |
| `tool_watch_ad` | `tool_popup_watch_click` | |
| `tool_reward` | `tool_popup_claim` | spec action `claim` |
| `tool_early_close` | `tool_popup_early_close` | |
| `tool_ad_failed` | `tool_popup_fail` | |
| `tool_upgrade` | `tool_popup_upgrade_click` | |
| `tool_close` | `tool_popup_close` | |
| `tool_use` | `puzzle_tool_success` | `tool`, `access`, `remaining` |
| `tool_exhausted` | removed | = `puzzle_tool_success` with `access=free`, `remaining=0` |
| `picture_open` | `puzzle_view` | picture params + `progress_percent` |
| `color_select` | `puzzle_color_select` | |
| `color_complete` | `puzzle_color_complete` | |
| `picture_fit` | `puzzle_fit_click` | |
| `picture_exit` | `puzzle_back` | |
| `picture_complete` | `puzzle_complete` | |
| `collection_reveal` | `puzzle_reveal_complete` | |
| `auto_switch_change` | `{screen}_auto_switch_toggle` | settings/onboarding |
| `replay_click` | `{screen}_replay_click` | done/my_work |
| `photo_save` | `{screen}_save_success` | done/my_work |
| `photo_permission` (status) | `photo_perm_success` / `photo_perm_cancel` | ios045 precedent |
| `share_click` | `{screen}_share_click` | done/my_work |
| `done_back` | unchanged | |
| `collection_open` | `collection_view` | `collection_id` |
| `my_work_tab` | `my_work_tab_select` | |
| `my_work_continue` | `my_work_continue_click` | |
| `my_work_finished_open` | `my_work_picture_select` | |
| `my_work_delete` | `my_work_delete_click` | |
| `setting_change` | `settings_option_change` | `setting`, `value` |
| `rate_click` | `{screen}_rate_click` | settings/rating |
| `rating_popup_view` | `rating_view` | |
| `rating_request` | `rating_review_start` | `request` is ad-only |
| `notification_open` | `notification_click` | |
| `notification_schedule` / `_failed` | `notification_schedule_success` / `notification_schedule_fail` | |
| `notification_preference` | `notification_pref_toggle` | Debug only |
| `notification_permission` (granted) | `notification_perm_success` / `notification_perm_cancel` | |
| `ad_lifecycle`, `ad_revenue` | removed | pod `{app}_ad_*` + `{screen}_{aoa\|inter}_*`; revenue see Q1 |

All names carry the `ios019_` prefix. All checked by hand against the action list and ≤40.

## Unresolved questions

1. Decided 2026-12-21: remove `ios019_ad_revenue` and `ios019_ad_lifecycle` (with `AdTracking.swift`). Accepted loss: per-format/placement/unit revenue in Firebase/BigQuery (`ad_impression_ios` has only `value`/`currency`). Both events added in `7a626ef` (2026-11-09), shipped since tag v1.0.1.
2. Pod tag: ios019 builds against local `../MobileAds` until a new tag exists (same gate as ios002).
3. Monet dashboards on old names: who tells them, when.
