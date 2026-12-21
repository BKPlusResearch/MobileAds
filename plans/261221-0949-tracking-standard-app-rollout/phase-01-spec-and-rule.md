# Phase 1 — Spec and rule

Files: `docs/tracking-standard.md`, AIKit `rules/analytics-tracking.md`, `plans/reports/ios045-event-rename-map-261221-1010.md` (regenerated).

1. Extend the action list (§2): `select`, `swipe`, `toggle`, `change`, `claim`, `unlock`, plus lifecycle `launch` and `resume` (screen code `app`: `{app}_app_launch`, `{app}_app_resume`). Each new action gets a meaning line and an event-count estimate for the 500 cap. Keep the "do not use" list and add the forbidden infixes `_click_`, `_tap_`, `_open_` (legacy `{screen}_click_{verb}` must not pass just because the verb is an action). Button events stay `{target}_click`. An action may be compound (`{target}_click`, `aoa_show`, `native_load_fail`); it is matched by suffix.
   <!-- Updated: Validation Session 1 - lifecycle names and click style decided -->
   <!-- Updated: Red Team Session 1 - forbidden infixes and compound actions -->
2. `purchase` is allowed on any screen (`{app}_{screen}_purchase`, for example `ios002_eve_pass_purchase`), not only `iap`. Every purchase event, `{app}_iap_*` included, carries the param `screen` = the screen code where the purchase happened. §8: widen `screen` to "screen that hosts the ad, or the screen where the purchase happened". `request/load/load_fail/reward` stay ad-only.
   <!-- Updated: Red Team Session 1 - user decision: purchase on any screen plus screen param -->
3. Screen codes are a `String` enum or `static let` literals listed in the tracking plan's "Mã" column. Never built from data (category slugs, item IDs): each distinct value becomes a new event name against the 500 cap.
4. New section "SwiftUI and hybrid apps": `TrackedButton` for button events; where to put `.trackedScreen` (NavigationStack destinations, tab roots, sheet content); a view mounted behind a modal (for example tabs behind a launch paywall) does not carry `.trackedScreen` until it is visible; `UIHostingController` screens use exactly one mechanism, no duplicate `_view`. Record the measured stack behavior from phase 3.
5. New section "Tracking lint" (replaces the audit text in §11 and the pod API "DEBUG validator" text): the build-phase lint from phase 2 checks every app's literal names whatever API the app logs through; the runtime validator runs only on names the pod composes (`ScreenTracker`, `TrackedButton`, pod AOA/inter). Build-phase snippet, output format, `// tracking-lint:disable:next <reason>`, skips (`*AdUnit*`, `*ProductID*`, `*Tests` dirs).
   <!-- Updated: Red Team Session 1 - user decision: SwiftLint-style build-phase lint, runtime validator only in ScreenTracker -->
6. §8 personal data: param values come only from fixed codes or enums. No user-typed text, names, emails, IDs that identify a user or a transaction, or free-form error messages (`error_code` only). The AIKit rule gets this as a sixth point.
7. Firebase send gate (pod API section, §11, migration): apps call `configureFirebase()` and set `FIREBASE_ANALYTICS_COLLECTION_ENABLED = NO` in Info.plist; no `setAnalyticsCollectionEnabled(true)` or bare `FirebaseApp.configure()` in app code. Known gap, stated in the spec: `BuildEnvironment.isAppStore` (`!isDebug && !isTestFlight`) is also true for Release builds installed from Xcode or ad hoc; fixing it is a separate decision.
8. Replace §12 with the migration procedure for released apps:
   - Inventory old names and every param (with a personal-data class per param).
   - Old-to-new table; param renames (`placement`→`source` on paywall). Ship the table as a BigQuery mapping view so dashboards can join old and new names across the mixed-version window.
   - 500-cap gate before release: `COUNT(DISTINCT event_name)` over all time in BigQuery plus the new names, plus the lint's estimate for pod-composed names. Whether old names keep counting per install after an upgrade is unverified; treat them as counting.
   - Order inside the app, one release branch: add the lint build phase → fix every lint error (renames, Firebase gate) → set `AnalyticsConfig.appCode` last.
   - Monet notice, release, compare by `app_version`. No parallel old+new logging. A rename cannot be rolled back for users who updated; a revert release keeps the new names.
9. Regenerate the ios045 rename map under the decided names (`app_launch`/`app_resume`, `swipe`/`toggle`/`change` as actions, no `_click_` infix); mark the old file superseded.
10. Align the AIKit rule: points 1–5 updated for the action list, the lint, purchase on any screen; point 6 personal data. Release checklist: lint build phase present and clean.

Done when: spec and rule agree; every rule in the spec is covered by the lint (phase 2) or the validator (phase 3), and the spec says which.
