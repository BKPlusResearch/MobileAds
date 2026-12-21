# ios045 pilot migration (2026-12-21)

Branch `feat/tracking-standard` in `ios045`, uncommitted. Not releasable until the MobileAds pod with ScreenTracker, `TrackedButton` and the lint script is tagged: the committed Podfile still pins 2.2.0, which lacks them.

## Done
- 175 event raw values renamed from `ios045-event-rename-map-261221-1125.md`; three paywall plan clicks merged into `paywall_plan_click` (params `plan`, `source`); app's own AOA/inter show/skip events removed (the pod fires them per screen).
- `_view` events now go through `AnalyticsTracker.enterScreen/leaveScreen` (wrap `ScreenTracker`); multi-step flows (onboarding, icon/theme install) use `enterStepScreen`.
- Paywall and shop: `placement` to `source`; `screen` on purchase events; `iap_trial_start|intro_purchase|paid_purchase` chosen by the receipt's offer kind, with `value`/`currency` when the charge is known; free-text `error` params replaced by fixed codes.
- Ad events (`ad_native_*`, `ad_reward_*`) carry `screen` = current screen.
- Firebase gate: `FirebaseLogger.configureFirebase()`, `FIREBASE_ANALYTICS_COLLECTION_ENABLED = NO` in `project.yml`/Info.plist, `AnalyticsConfig.appCode = "ios045"`.
- `Tracking Lint` pre-build script in `project.yml`; five `ios052_*` cache keys carry a disable marker; `docs/event-tracking.md` and `AnalyticsEventCatalogTests` updated.

## Evidence
- Lint on ios045: `SUMMARY events=234 errors=0 warnings=1 skipped_files=27 disabled_lines=5`; also ran inside `xcodebuild` (BUILD SUCCEEDED).
- Tests: 145 run; 4 failures that also fail without my changes (baseline run with the lint phase stubbed): two `CatalogRepositoryTests`, `CustomIconProfileTests`, `ProfileSigningTests`. `StoreKitIntegrationTests` failed once in the full run and passed alone (flaky, touches no changed code).
- Simulator launch: `ios045_splash_view` logged through the pod, no assertion. Other screens, ads and purchases were not driven on screen.

## Needs a decision or follow-up
- Built against `:path => '../MobileAds'` (Podfile and lock reverted afterwards; local copy at the scratchpad). Pod must be tagged, then Podfile pinned to it. The lint path `${PODS_ROOT}/MobileAds/scripts/` does not exist for `:path` pods; I copied the script into `ios045/Pods/MobileAds/scripts/` (ignored by git) to build.
- Lint does not see screen codes passed to `enterScreen("...")`, so `estimate` undercounts screens x 7 for this app (marked 234; real is about 234 + 7 x ~35). Extend the lint to `enterScreen`/`enterStepScreen` or accept.
- `ios045_rating_view` and `ios045_coin_*` kept as app events; `claim`/`unlock` buttons stay `_click`.
- Dashboards: Monet must be told before release; old names do not roll back.
- Release 500-cap gate (BigQuery distinct names) not run.
