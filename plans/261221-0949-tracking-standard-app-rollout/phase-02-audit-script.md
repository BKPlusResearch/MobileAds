# Phase 2 — Tracking lint (SwiftLint-style build phase)

Files: `scripts/tracking-audit.sh`, `MobileAds.podspec` (`preserve_paths`), fixture repo plus runner under `scripts/` (for example `scripts/tracking-audit-fixture/` and `scripts/test-tracking-audit.sh`).

<!-- Updated: Red Team Session 1 - user decision: the audit becomes a SwiftLint-style build-phase lint; errors fail the build -->

Runs two ways with the same rules: CLI `tracking-audit.sh <repo-path> <app-code>` (release checklist) and an app Run Script build phase:

```sh
"${PODS_ROOT}/MobileAds/scripts/tracking-audit.sh" "${SRCROOT}" iosNNN
```

The podspec has no `preserve_paths` today, so the script is not installed into `Pods/`; add `spec.preserve_paths = "scripts/tracking-audit.sh"` and confirm the file lands in `Pods/MobileAds/scripts/` after `pod install` in a scratch app.

Output (Xcode parses it and shows it on the line): `<abs-file>:<line>: error: <name> — <reason>` and `warning:` the same way; then `SUMMARY events=<n> errors=<n> warnings=<n> skipped_files=<n> disabled_lines=<n> estimate=<n>`. `-v` lists skipped files and disabled lines. Exit 0 clean, 1 errors (fails the build), 2 bad usage. Warnings never fail.

Extraction: replace `grep -rnoE` (it drops the line, so a marker or comment cannot be seen) with a full-line grep plus awk that extracts literals and sees the marker and `//` comments on the same and previous line. Stock `/bin/bash` 3.2 and `/usr/bin/grep` (BSD) only.

Skips and markers:
- `--exclude-dir='*Tests'` (no trailing slash: with `*Tests/` BSD grep excludes nothing, tested), plus Pods, build, DerivedData, .build.
- Files named `*AdUnit*` or `*ProductID*`.
- `// tracking-lint:disable:next <reason>` on the line before, or `// tracking-lint:disable:this <reason>` on the line. A marker without a reason is an error. A disabled line that also contains a log call (`logEvent(`, `.track(`, `log(`) is an error.
- Comment lines are skipped.

Errors:
- prefix ≠ app code; characters outside `[a-z0-9_]`; length > 40.
- action not in the extended list (suffix match; compound actions allowed); forbidden suffixes `_tap/_open/_impression/_dismiss`; forbidden infixes `_click_`, `_tap_`, `_open_`.
- `request/load/load_fail/reward` outside `_ad_`; app literals with `_aoa_`/`_inter_` whose action is not `show|close|show_fail`; `show`/`show_fail` outside ads.
- screen code > 14: taken from the tracking plan's "Mã" column (`docs/event-tracking.md` or `docs/tracking-plan.md`) and from literal `enter("…")`, `.trackedScreen("…")`, `track(screen: "…")`; `TrackedButton("…")` / `track("…")` literals checked against the remaining length budget.
- `source` passed as `"unknown"` (match `source` on a word boundary).
- Firebase gate: `setAnalyticsCollectionEnabled(true)` or `FirebaseApp.configure()` in app code.

Warnings: runtime-composed literals (`\(`); `estimate` (literals + screens × 7: one `_view` plus six pod AOA/inter names) above 400, i.e. 80% of Firebase's 500.

Done when: `scripts/test-tracking-audit.sh` runs the fixture with `/bin/bash` and `/usr/bin/grep` and asserts exit code and the exact error lines for every rule above, including: a literal in `XTests/` not reported; `*AdUnit*`/`*ProductID*` files skipped; marker with and without a reason; marker on a log-call line; a legacy `x_click_close`; a `purchase` on a non-iap screen passing; Xcode output format.
