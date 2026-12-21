# Phase 3 — Validator and SwiftUI helper

Files: `MobileAds/FirebaseLogger/AnalyticsNameValidator.swift`, `MobileAds/FirebaseLogger/ScreenTracker.swift`, `MobileAds/SwiftUI/` (new `TrackedButton.swift`), `scripts/test-analytics-name-validator.sh` plus its `main.swift`.

<!-- Updated: Red Team Session 1 - user decision: runtime validator only on pod-composed names; the logEvent(name:) entry point from Validation Session 2 is dropped (it reached no ios045/ios052 event) -->

Runtime validator scope: only names the pod composes, i.e. `ScreenTracker.log` (`ScreenTracker.swift:128`), which covers `enter`, `track`, `TrackedButton` and the pod AOA/inter events from `trackFromPod` (`AdMobHelper+FullScreenDelegate.swift:190`). `FirebaseLogger.logEvent(name:)` is unchanged: no validation, no new `appCode` read, so no thread or double-validation issue. App literals are covered by the phase 2 lint. DEBUG keeps `assertionFailure`; Release keeps truncation to 40.

- Pure, Foundation-only surface (no `AnalyticsConfig` read inside): `violation(appCode:screen:action:) -> String?`. `validated(appCode:screen:action:)` calls it, asserts, returns the possibly truncated name. One caller: `ScreenTracker.swift:128`.
- Rules: extended action list from phase 1, `launch`/`resume` included; action matched by equality or `_<action>` suffix so compound actions pass (`create_click`, `aoa_show`, `inter_show_fail`, `native_load_fail`); forbidden infixes `_click_`, `_tap_`, `_open_`; screen ≤14; ad check = `screen == "ad"` or action prefix `aoa_`/`inter_` (the joined-name `_aoa_` test does not port to parts); `request/load/load_fail/reward` only in ads; `purchase` allowed on any screen.
- `ScreenTracker.log` with `fromPod == false` and screen `unknown`: DEBUG `assertionFailure` (an app button tapped while the stack is empty would log `{app}_unknown_x_click`).
- `TrackedButton("create") { … } label: { … }`: logs `{app}_{current}_create_click`, then runs the action; fires only on a real tap and respects `.disabled`. Not a `.trackClick` modifier.
  <!-- Updated: Validation Session 2 - TrackedButton chosen over modifier -->
- Tests: `scripts/test-analytics-name-validator.sh` compiles `AnalyticsNameValidator.swift` + `main.swift` with `swiftc`, asserts the compile succeeded before running, and exits non-zero on any failed case. Tests call `violation(...)` only (calling `validated` on a bad name traps at `-Onone`). Cases: positive pod cases (`aoa_show`, `inter_close`, `inter_show_fail`, screen `ad` + `native_load_fail`), `create_click`, `app`+`launch`, `eve_pass`+`purchase`; negative `x_click_close`, `tap`, 15-char screen, `load` outside ads, `show` outside ads, 41 chars. `project.pbxproj` and the empty `TestAdsTests` target stay untouched.
  <!-- Updated: Validation Session 1 - test approach decided -->
- SwiftUI stack acceptance (pass/fail, measured in a running app on the simulator, results written to the spec): stack contents and `_view` count after TabView switch, NavigationStack push/pop, sheet dismiss, a view mounted behind a full-screen modal, and a full-screen ad over a `UIHostingController` screen. A fail is fixed in the pod or written into the spec as a placement rule, not left as a note.

Done when: validator tests pass; the five stack cases each have a recorded pass, or a fix, or a spec rule.
