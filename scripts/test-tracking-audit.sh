#!/bin/bash
# Runs tracking-audit.sh over the fixture apps with stock /bin/bash and BSD tools,
# and asserts exit codes, exact lint lines and the Xcode output format.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
LINT="$HERE/tracking-audit.sh"
FX="$HERE/tracking-audit-fixture"
FAILS=0; CASES=0
ok()   { CASES=$((CASES + 1)); }
fail() { CASES=$((CASES + 1)); FAILS=$((FAILS + 1)); echo "FAIL: $1"; }
expect_line() { # <output> <exact line>
  if printf '%s\n' "$1" | grep -qxF -- "$2"; then ok; else fail "missing line: $2"; fi
}
expect_absent() { # <output> <substring>
  if printf '%s\n' "$1" | grep -qF -- "$2"; then fail "unexpected: $2"; else ok; fi
}
line_of() { grep -nF -- "$2" "$1" | head -1 | cut -d: -f1; }

[ -x "$LINT" ] && ok || fail "lint script not executable"

# --- usage ---
/bin/bash "$LINT" >/dev/null 2>&1; [ $? -eq 2 ] && ok || fail "no args must exit 2"
/bin/bash "$LINT" "$FX/clean" "IOS99" >/dev/null 2>&1; [ $? -eq 2 ] && ok || fail "bad app-code must exit 2"
/bin/bash "$LINT" "$FX/nope" ios099 >/dev/null 2>&1; [ $? -eq 2 ] && ok || fail "bad path must exit 2"

# --- clean app: exit 0, no diagnostics ---
OUT=$(/bin/bash "$LINT" "$FX/clean" ios099 2>&1); RC=$?
[ $RC -eq 0 ] && ok || fail "clean fixture exit $RC"
expect_line "$OUT" "SUMMARY events=10 errors=0 warnings=0 skipped_files=0 disabled_lines=0 estimate=33"
expect_absent "$OUT" ": error:"

# --- dirty app ---
OUT=$(/bin/bash "$LINT" -v "$FX/dirty" ios099 2>&1); RC=$?
[ $RC -eq 1 ] && ok || fail "dirty fixture must exit 1, got $RC"
ROOT=$(cd "$FX/dirty" && pwd)
B="$ROOT/App/Bad.swift"
e() { expect_line "$OUT" "$B:$(line_of "$B" "$1"): error: $2"; }
w() { expect_line "$OUT" "$B:$(line_of "$B" "$1"): warning: $2"; }
e 'app099_home_view' 'app099_home_view — prefix "app099" is not "ios099"'
e 'ios099_Home_view' 'ios099_Home_view — characters outside [a-z0-9_]'
LONG=ios099_home_this_is_a_very_long_name_view
e "$LONG" "$LONG — length ${#LONG} exceeds 40"
e 'ios099_home_tap"' 'ios099_home_tap — forbidden action suffix'
e 'ios099_home_click_close' 'ios099_home_click_close — forbidden infix _click_/_tap_/_open_ (use {target}_click)'
e 'unknownAction' 'ios099_home_wiggle — action is not in the allowed list'
e 'ios099_home_load' 'ios099_home_load — request/load/load_fail belong to {app}_ad_* only'
POD='events are fired by the MobileAds pod; do not log them in the app'
e 'ios099_ad_aoa_request' "ios099_ad_aoa_request — {app}_ad_* $POD"
e 'ios099_ad_reward_click' "ios099_ad_reward_click — {app}_ad_* $POD"
e 'ios099_home_reward' 'ios099_home_reward — action is not in the allowed list'
e 'ios099_home_aoa_start' 'ios099_home_aoa_start — AOA/inter action must be show, close or show_fail'
e 'ios099_home_show' 'ios099_home_show — show is only for ads; use view'
w 'composed' 'ios099_\(Bad.self)_view — runtime-composed name, not checked'
e 'source: "unknown"' 'source — "unknown" passed as source'
e 'setAnalyticsCollectionEnabled(true)' 'setAnalyticsCollectionEnabled(true) — use FirebaseLogger.configureFirebase()'
e 'FirebaseApp.configure()' 'FirebaseApp.configure() — use FirebaseLogger.configureFirebase()'
e 'ScreenTracker.enter(' 'averyveryverylongscreen — screen code length 23 exceeds 14'
e 'track("tapped")' 'track("tapped") — action is not in the allowed list'
w 'TrackedButton(' 'TrackedButton("a_really_long_target_name") — name exceeds 40 characters when the screen code has 14'
# markers: no reason is an error and does not disable the next line
NOREASON=$(grep -nx '    // tracking-lint:disable:next' "$B" | head -1 | cut -d: -f1)
expect_line "$OUT" "$B:$NOREASON: error: tracking-lint:disable:next — marker without a reason"
e 'ios099_banner_chooseletter' 'ios099_banner_chooseletter — action is not in the allowed list'
expect_line "$OUT" "$B:$(line_of "$B" 'Analytics.logEvent'): error: tracking-lint:disable — marker on a line that logs an event"
expect_absent "$OUT" 'ios099_native_warning'
expect_absent "$OUT" 'ios099_native_edit'
expect_absent "$OUT" 'ios099_commented_tap'
# skips: *Tests dirs, *AdUnit* and *ProductID* files
expect_absent "$OUT" 'SkipTests.swift:'
expect_absent "$OUT" 'ios099_tests_tap'
expect_absent "$OUT" 'ios052_banner_home'
expect_absent "$OUT" 'ios052_pro_weekly'
expect_line "$OUT" "note: skipped $ROOT/FixtureTests/SkipTests.swift"
expect_line "$OUT" "note: skipped $ROOT/Skipped/AppAdUnitID.swift"
expect_line "$OUT" "note: skipped $ROOT/Skipped/StoreProductIDs.swift"
# purchase on a non-iap screen, ad names: nothing reported for Good.swift
expect_absent "$OUT" "App/Good.swift:"
# tracking plan
P="$ROOT/docs/tracking-plan.md"
expect_line "$OUT" "$P:4: error: waytoolongscreen1 — screen code length 17 exceeds 14"
expect_line "$OUT" "$P:4: error: ios099_plan_wiggle — action is not in the allowed list"
NOTPOD='not a pod ad event (AdMob logs clicks, impressions and rewards; native and banner are not tracked)'
expect_line "$OUT" "$P:$(line_of "$P" 'ios099_ad_native_show'): error: ios099_ad_native_show — $NOTPOD"
expect_line "$OUT" "$P:$(line_of "$P" 'ios099_ad_reward_reward'): error: ios099_ad_reward_reward — $NOTPOD"
expect_absent "$OUT" 'ios099_ad_reward_close'
expect_absent "$OUT" 'ios099_ad_inter_load_fail'
# summary and Xcode format
SUM=$(printf '%s\n' "$OUT" | grep '^SUMMARY ')
case "$SUM" in
  *"skipped_files=3 disabled_lines=3"*) ok ;;
  *) fail "summary counts: $SUM" ;;
esac
BADFMT=$(printf '%s\n' "$OUT" | grep -E ': (error|warning):' | grep -vE '^/.*:[0-9]+: (error|warning): ' | head -1)
[ -z "$BADFMT" ] && ok || fail "not in Xcode format: $BADFMT"

echo "tracking-audit tests: $((CASES - FAILS))/$CASES passed"
[ $FAILS -eq 0 ]
