# Tracking rule: verification report (2026-12-21)

Plan: `plans/261221-0949-tracking-standard-app-rollout/plan.md`. No app code was edited and no build phase was added to any app.

## Checks run

| Check | Result |
|---|---|
| `scripts/test-tracking-audit.sh` (stock `/bin/bash`, BSD tools) | 42/42 passed, exit 0 |
| `scripts/test-analytics-name-validator.sh` | 39/39 passed, exit 0; a deliberately wrong case makes it exit 1 (checked) |
| Pod sources compile (`ScreenTracker`, validator, `TrackedButton`, `TrackedScreenModifier`) | `** BUILD SUCCEEDED **` in a scratch SwiftUI app that links the real files with a stubbed logger. `MobileAds.xcodeproj` cannot build the pod on its own (missing file references, Pods deployment targets); that failure predates this change |
| `pod ipc spec` | `preserve_paths = scripts/tracking-audit.sh` |

Not verified: that the script lands in `Pods/MobileAds/scripts/` after a real `pod install` of a tagged release (a `:path` pod never cleans files, so it proves nothing). Check on the first tagged release.

## Lint on real apps (read-only, `-v`)

| App | Exit | SUMMARY |
|---|---|---|
| ios002 (UIKit) | 1 | events=144 errors=6 warnings=0 skipped_files=2 estimate=326 |
| ios045 (SwiftUI, legacy) | 1 | events=242 errors=341 warnings=0 skipped_files=27 estimate=242 |
| ios052 (`click_X`) | 1 | events=154 errors=109 warnings=1 skipped_files=21 estimate=154 |

Matches the phase 4 expectations except one extra finding:

- **ios002:** exactly the six Remote Config keys (`RemoteKey.swift:63,65,77,79,81,83`), all needing `tracking-lint:disable`. `ios002_eve_pass_purchase` and `ios002_xmas_offer_purchase` pass.
- **ios045:** 270 `_click_` infix, 52 unknown action, 6 `show` outside ads, 4 AOA/inter `skip`, 2 suffix (`app_open`, once in code and once in `docs/event-tracking.md`), gate errors at `AnalyticsTracker.swift:18` and `AppStartup.swift:51`. `AppAdUnitID*.swift` and `GlassmoTests/` skipped. **Marker needed:** `ios052_*` cache keys at `OnboardingAdCoordinators.swift:7,8` plus `72,73,74` (the plan expected only 7-8; lines 72-74 are an extra finding).
- **ios052:** 77 infix, 24 unknown action, 4 suffix, 3 request/load/reward outside `_ad_`, gate error at `ContentSource.swift:25`, one runtime-composed warning (`OnboardingView.swift:116`). `StoreKitProductIDs.swift` and `CozyCanvasTests/` skipped. **Marker needed:** `LanguageViewModel.swift:35,36` and `NativeAdSlot.swift:40,41,44,45,46`.

Renames for ios045 are in `ios045-event-rename-map-261221-1125.md`. Per-app rename lists beyond that are the app's own migration task.

## ios002 runtime validator

ios002 passes screens only through `ScreenTracker.enter` (no `track` or `TrackedButton`). Its 26 screen codes (`AppAnalytics.swift:50-81`) with `view` and the six pod ad actions: 182 names, 0 violations. A pod bump will not assert for ios002 on these.

## SwiftUI stack measurements

Recorded in `docs/tracking-standard.md` (SwiftUI và hybrid). Four cases pass; a view behind a launch `fullScreenCover` logs a stray `_view` unless `.trackedScreen` is applied only once it is visible, which is now a spec rule and was measured.

## Unresolved questions

- Migration order across apps and who tells Monet for each (plan item, unchanged).
- ios002 must add `tracking-lint:disable` to the six keys before it adds the build phase.
- `BuildEnvironment.isAppStore` is also true for Xcode and ad hoc Release builds (known gap, separate decision).
- Whether old event names keep counting toward the per-install 500 cap after an upgrade.
- The stack measurements ran on iOS 27.0 only, with a simulated ad presentation, not the AdMob SDK.
