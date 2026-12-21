# Phase 4 — Verify on real apps (read-only)

Run the new lint as CLI on ios002 (UIKit, standard), ios045 (SwiftUI, legacy), ios052 (SwiftUI/hybrid, `click_X`). Report exit code, SUMMARY and the error lines per app. Do not edit any app or add the build phase to any app.

Expected before running (a mismatch is a finding, not a reason to change the expectation):
- ios002: exit 1 only because of the six Remote Config keys in `RemoteKey.swift:63,65,77,79,81,83` (not events; each needs a `disable` marker). `ios002_eve_pass_purchase` and `ios002_xmas_offer_purchase` pass (purchase on any screen). Any other error is listed.
- ios045: exit 1 with legacy names (`click_X`, unknown verbs). `ios052_*` constants in `AppAdUnitID.swift` skipped by `*AdUnit*`; `GlassmoTests/` skipped; `ios052_*` cache keys in `OnboardingAdCoordinators.swift:7-8` listed as marker-needed; `setAnalyticsCollectionEnabled(true)` at `AnalyticsTracker.swift:18` and `FirebaseApp.configure()` at `AppStartup.swift:51` reported by the Firebase gate rule.
- ios052: exit 1 with legacy names (including the `_click_close`/`_click_claim` forms the infix rule now catches). `StoreKitProductIDs.swift` and `CozyCanvasTests/` skipped; placement keys in `NativeAdSlot.swift:40-46` and `LanguageViewModel.swift:35-36` listed as marker-needed; `FirebaseApp.configure()` at `ContentSource.swift:25` reported.

Split each app's list into "renames" and "needs a marker". For ios002, also run its `ScreenTracker` screens (enum raw values passed at `BaseVC.swift:46`) with their actions through the compiled `violation(...)` harness from phase 3: those names are the only ios002 names the runtime validator sees, and any failure would assert in DEBUG after a pod bump.

<!-- Updated: Red Team Session 1 - expectations written per app; ios002 runtime check limited to ScreenTracker names -->

Done when: results compared with the expectations above; gaps listed as follow-ups.
