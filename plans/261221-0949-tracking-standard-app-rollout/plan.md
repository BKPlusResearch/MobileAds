---
title: "Cross-project tracking rule: spec, lint, validator"
description: "Make the tracking standard fit every BKPlus app (SwiftUI, UIKit, hybrid, apps with legacy event names) and give each app a migration path."
status: completed
priority: P1
branch: new-MobileAds
tags: [analytics, rule, swiftui, uikit]
blockedBy: []
blocks: []
created: 2026-12-21
---

# Cross-project tracking rule

Supersedes the earlier "migrate nine apps" plan. App code is not touched by this plan; per-app migration is a later, per-app decision.

## Contract

- **Outcome:** one rule that applies to every BKPlus iOS app: AIKit rule `analytics-tracking.md`, `docs/tracking-standard.md`, `scripts/tracking-audit.sh` (a SwiftLint-style build-phase lint, also run as CLI), `AnalyticsNameValidator` (runtime, pod-composed names only). It works for SwiftUI, UIKit and hybrid apps, and every app, including released ones, migrates to it.
- **Decisions (user):** all apps migrate, no grandfathering. The fixed action list is extended in a controlled way (adds `select`, `swipe`, `toggle`, `change`, `claim`, `unlock`, `launch`, `resume`). Button events stay `{target}_click`. `purchase` is allowed on any screen and every purchase event carries `screen`. App literals are checked by the build-phase lint (errors fail the build); the runtime validator runs only in `ScreenTracker` and keeps `assertionFailure` in DEBUG. ios045's own Monet spec is ignored; it is a test case only.
- **Constraints:** no app code or release changes. Renames break data continuity (spec §12), so the rule must carry a concrete migration procedure. Firebase caps 500 event names per app; every extension is checked against that.
- **Non-goals:** migrating any app, AppsFlyer/attribution, ios055.
- **Acceptance:** lint fixture and validator tests pass; the lint ships in the pod (`preserve_paths`) and its output shows inline in Xcode; on ios002 (UIKit), ios045 (SwiftUI, legacy) and ios052 (`click_X`) the lint matches the per-app expectations written in phase 4, with comments ignored, `*AdUnit*`/`*ProductID*` files and `*Tests` dirs skipped, and remaining non-event lines listed per app for the app to mark; the runtime validator covers every pod-composed name (`ScreenTracker`, `TrackedButton`, pod AOA/inter) and checks screen ≤14; the five SwiftUI stack cases have a recorded result; spec has a SwiftUI/hybrid section and a migration section; AIKit rule and spec agree.

## Evidence

- Naming today: ios002 `X_click` (matches standard); ios019/031 `X_click` plus `_open/_failed/_impression/_tap`; ios052 and ios045 `click_X`; ios051 `tap_X`; ios007/037 no screen code. Only ios002 follows the standard.
- ios045 uses ~26 verbs outside the action list (swipe, toggle, change, pick, clear, hold, delete, remove, permission allow/deny, app_open/resume, coin earn/spend). Old-to-new map for ios045: `plans/reports/ios045-event-rename-map-261221-1010.md`.
- Audit false positives on ios045: ad unit IDs with another app's prefix, `app_open`.
- Logging paths: ios045 (`Glassmo/Integrations/AnalyticsTracker.swift:24`) and ios052 (`CozyCanvas/Integrations/FirebaseAnalyticsTracker.swift:10`) call `Analytics.logEvent` directly; only ios002 goes through `FirebaseLogger` (`AppAnalytics.swift:185`). Hence a build-time lint, not a runtime check, is what covers every app.
- The ios045 rename map predates the Session 1 decisions (`app_start`, `app_resume_start`); phase 1 regenerates it.

## Phases

| # | Phase | Status |
|---|---|---|
| 1 | [Spec and rule](phase-01-spec-and-rule.md) | completed |
| 2 | [Tracking lint](phase-02-audit-script.md) | completed |
| 3 | [Validator and SwiftUI helper](phase-03-validator-and-swiftui-helper.md) | completed |
| 4 | [Verify on real apps, read-only](phase-04-verify-on-real-apps.md) | completed, see plans/reports/tracking-rule-verification-261221-1145.md |

## Gates for the user

- Final action list and lifecycle names (phase 1) before lint and validator encode them.
- Any pod tag or push.

## Decisions after delivery (2026-12-21, user)

- Migration order: pilot on ios045 first.
- ios002 `tracking-lint:disable` markers: handled later.
- Whether old event names keep counting toward the 500 cap: skipped.
- Stack measurements (iOS 27.0, simulated ad only): accepted.

## Unresolved questions

- Migration order and who tells Monet for each app.
- ios002's six Remote Config keys need a `tracking-lint:disable` marker before ios002 adds the build phase; ios002 decides when.
- `BuildEnvironment.isAppStore` is true for a Release build on the simulator (measured: receipt is `StoreKit/receipt`); Xcode-to-device and ad hoc not measured. Known gap; fixing it is a separate decision.
- Whether event names logged by an older app version keep counting toward the per-install 500 cap after an upgrade (Firebase docs do not say; the migration gate assumes they do).

## Validation Log

### Session 1 (2026-12-21)

Verification (Standard tier, 4 phases): claims checked 16, verified 14, failed 2, unverified 2.
- Verified: referenced files exist (spec, audit script, validator, `TrackScreenModifier.swift`, AIKit rule, ios045 rename map); spec sections 1–12 present; ios002 uses `AnalyticsConfig.appCode` and `ScreenTracker`; naming-style counts per app (measured in the scan).
- Failed (fixed in phases 2 and 3): (1) the pod tracks no test sources, only empty `TestAdsTests`/`TestAdsUITests` targets in `project.pbxproj`, so "unit tests" had nowhere to run; (2) the audit is a literal grep, so "only names that reach a log call" was not implementable without a parser.
- Unverified until phase 3 and 4 measure them: `onAppear`/`onDisappear` order with TabView/sheet, and behavior of a full-screen ad over a hosting-controller screen; the event-count estimates for the 500 cap.

Decisions:
1. Validator tests: standalone `swiftc` script in `scripts/`, no `project.pbxproj` change.
2. Audit scope: literal scan plus `// tracking-audit:ignore` marker plus skip `*AdUnit*` files. *(Superseded by Red Team Session 1: marker `// tracking-lint:disable:next <reason>`, plus `*ProductID*` and `*Tests` skips.)*
3. Lifecycle: add `launch` and `resume` actions (`{app}_app_launch`, `{app}_app_resume`).
4. Button events stay `{target}_click`.

### Whole-Plan Consistency Sweep

Searched plan.md and all phases for `app_start`, `app_resume_start`, "unit tests per rule", "reach a log call", and `click_X`. Remaining mentions are only in the Evidence section (describing how apps name events today) and in the Validation Log. No contradiction left. Correction found during the sweep: ios045's `ios052_*` constants sit in `AppAdUnitID.swift` (matches `*AdUnit*`) but also in `OnboardingAdCoordinators.swift` and `GlassmoTests/AdFoundationTests.swift`, which do not. With the chosen mechanism the audit on ios045 will still report those lines until the app adds the marker, so the acceptance line "no false positives on ad unit IDs" holds only after each app marks its own such lines. Phase 4 records the remaining lines per app instead of editing ios045.

### Session 2 — 2026-12-21
**Trigger:** `/ak-plan validate` before implementation.
**Questions asked:** 4

#### Verification Results
- Tier: Standard (4 phases). Claims checked: 15. Verified: 11 | Failed: 3 | Unverified: 1.
- Verified: spec §2/§5/§7/§11/§12 content; `allowedActionSuffixes` in `AnalyticsNameValidator.swift`; validator's only caller `ScreenTracker.swift:128`; `TrackScreenModifier.swift` uses `onAppear`/`onDisappear`; AIKit rule five points; audit exit codes 0/1/2 and SUMMARY line; repos ios002/ios045/ios052 exist; ios002 sets `appCode` (`AppDelegate.swift:67`), ios045/ios052 do not; current audit on ios002: exit 0, `SUMMARY events=145 errors=0 warnings=0`.
- Failures:
  1. [Contract] Validator never sees app-enum events: ios045/ios052 log via `FirebaseLogger.logEvent(name:)` (`FirebaseLogger.swift:79`), which skips `AnalyticsNameValidator`.
  2. [Fact] `validated(_:)` gets only the joined name, so "screen ≤14" cannot be checked there.
  3. [Fact] Audit false positives beyond ad units on ios052: product IDs in `StoreKitProductIDs.swift:11-17` (one is 41 chars), placement key at `NativeAdSlot.swift:40`, literals in `CozyCanvasTests/`.
- Unverified: a `.trackClick` modifier cannot hook a Button's action (by SwiftUI API design, not measured).

#### Questions & Answers
1. **[Architecture]** Where should the validator run? Options: also in `logEvent(name:)` | ScreenTracker only. **Answer:** also in `logEvent(name:)`. **Rationale:** otherwise apps on their own enums are never checked.
2. **[Architecture]** How to check screen ≤14? Options: pass screen separately | audit only. **Answer:** pass screen separately.
3. **[Scope]** What should the audit skip? Options: Tests + AdUnit + ProductID | AdUnit + marker | Tests + AdUnit. **Answer:** Tests + AdUnit + ProductID.
4. **[Architecture]** SwiftUI click helper form? Options: `TrackedButton` wrapper | `.trackClick` modifier | no helper. **Answer:** `TrackedButton` wrapper.

> **Correction (Red Team Session 1):** Failure 1 above is wrong. ios045 and ios052 call `Analytics.logEvent` directly, not `FirebaseLogger.logEvent(name:)`. Decision 1 rested on it; the user decided again in the Red Team Review below (SwiftLint-style lint; runtime validator only in `ScreenTracker`). Decisions 1 and 3 of this session are superseded; 2 (signature) and 4 (`TrackedButton`) stand.

#### Confirmed Decisions
- Validator entry points: `ScreenTracker` plus `FirebaseLogger.logEvent(name:)`, the latter only when `appCode` is set and the name starts with `{appCode}_`, so legacy apps without `appCode` do not assert.
- Validator signature `validated(appCode:screen:action:)`.
- Audit skips `*AdUnit*`, `*ProductID*` files and `*Tests/` dirs, plus the per-line marker.
- Button helper: `TrackedButton`.

#### Impact on Phases
- Phase 1: spec documents `TrackedButton`, both validator entry points, the audit skips.
- Phase 2: ProductID and test-dir skips; fixture and done-line updated.
- Phase 3: signature change, second entry point (no double validation), `TrackedButton`.
- Phase 4: ios052 skip checks; ios002 names checked against the extended list (assert risk after pod bump).

### Whole-Plan Consistency Sweep (Session 2)
- Files reread: plan.md, phase-01..04.
- Decision deltas checked: 4 (`.trackClick`, "ad unit files skipped"/"ad-unit lines", validator scope, screen ≤14 location).
- Reconciled stale references: acceptance line in plan.md; phase 2 done-line; phase 3 helper bullet.
- Unresolved contradictions: 0. The ios002 assert risk is an open question, not a contradiction.

## Red Team Review

### Session 1 — 2026-12-21
**Reviewers:** Security Adversary, Failure Mode Analyst, Assumption Destroyer (Standard tier: Fact Checker + Contract Verifier).
**Findings:** 15 after dedup (15 accepted, 3 of them in part; 0 rejected). **Severity:** 1 Critical, 10 High, 4 Medium.
Blocking findings re-checked against source by the controller before adjudication (logging paths, ios002 purchase names, compound pod actions, RemoteKey literals, stale rename map, `isAppStore`, BSD `--exclude-dir` glob tested in scratch).

| # | Finding | Severity | Disposition | Applied To |
|---|---|---|---|---|
| 1 | `logEvent(name:)` entry point reaches no ios045/ios052 event (Session 2 fact wrong) | Critical | Accept (user re-decided) | plan, phase 1, 2, 3 |
| 2 | Popup `_purchase` names in ios002 would assert; phase 4 used suffix list only | High | Accept (user: purchase on any screen + `screen` param) | phase 1, 3, 4 |
| 3 | Compound actions, double validation, `appCode` thread read unspecified | High | Accept (moot parts dropped with the entry point; suffix matching specified) | phase 3 |
| 4 | Suffix-only check passes legacy `_click_close`-style names | High | Accept | phase 1, 2, 3 |
| 5 | Lint flags non-event keys; `grep -o` hides markers; silent skips; no expected exit codes | High | Accept | phase 2, 4 |
| 6 | `--exclude-dir='*Tests/'` excludes nothing on BSD grep | High | Accept | phase 1, 2 |
| 7 | swiftc harness traps on negative cases; gate logic untested | High | Accept | phase 3 |
| 8 | Data-driven screen codes unchecked; literal `enter("…")` check matches 0 calls | High | Accept in part (spec rule + tracking-plan column check; release-truncation behavior left as follow-up) | phase 1, 2 |
| 9 | `TrackedButton` under `unknown` or a hidden screen; stack order only a note | High | Accept | phase 1, 3 |
| 10 | 500 cap counts literals only; old+new names during migration | High | Accept | phase 1, 2 |
| 11 | ios045 rename map stale against Session 1 | High | Accept | phase 1, plan |
| 12 | No migration order, rollback statement or continuity bridge | Medium | Accept | phase 1 |
| 13 | App Store-only send gate missing from rule; ios045/052 violate it; `isAppStore` true for Xcode/ad hoc Release | High | Accept in part (spec, migration, lint rule; `isAppStore` fix = known gap) | phase 1, 2, plan |
| 14 | No personal-data rule for params | Medium | Accept in part (spec §8 + rule; no audit param heuristic) | phase 1 |
| 15 | `{appCode}_` prefix gate skips wrong-prefix names | Medium | Accept (moot: entry point dropped; lint checks prefix) | phase 2 |

#### User decisions
1. Validator coverage for apps with their own tracker → a SwiftLint-style build-phase lint (own script, Xcode `file:line: error:` output, `// tracking-lint:disable:next <reason>`).
2. Runtime validator → only in `ScreenTracker` (pod-composed names); `logEvent(name:)` stays unvalidated.
3. Lint severity → errors fail the build; runtime-composed names are warnings.
4. DEBUG runtime behavior → keep `assertionFailure`.
5. Purchase → allowed on any screen, name follows the format, every purchase event carries `screen` (user: "cho phép ở mọi màn nhưng key theo rule. có thêm param màn mua nữa"; read as: `screen` param = purchase screen).
6. Apply all accepted findings.

### Whole-Plan Consistency Sweep
- Files reread: plan.md, phase-01..04.
- Decision deltas checked: 6 (logEvent entry point dropped, audit→lint, `*Tests/`→`*Tests`, purchase placement, marker name `tracking-audit:ignore`→`tracking-lint:disable`, rename map superseded).
- Reconciled: plan.md title, contract, acceptance, evidence, phase table, gates, unresolved; Session 2 log marked superseded where wrong.
- Unresolved contradictions: 0 (see grep below; remaining old terms are in historical logs only).
