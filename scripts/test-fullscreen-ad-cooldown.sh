#!/bin/bash
# Compiles the cooldown rules, the paywall token, the first-use hold and the presentation gate with the standalone cases in
# fullscreen-ad-cooldown-tests/main.swift and runs them. Non-zero on any failed case
# or a failed compile.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
POLICY="$HERE/../MobileAds/AdMobHelper/FullScreenAdCooldownPolicy.swift"
TOKEN="$HERE/../MobileAds/AdMobHelper/AdBlockToken.swift"
HOLD="$HERE/../MobileAds/AdMobHelper/FirstUseHold.swift"
GATE="$HERE/../MobileAds/SwiftUI/PresentationAttemptGate.swift"
OUT=$(mktemp -d "${TMPDIR:-/tmp}/cooldown-tests.XXXXXX") || exit 2
trap 'rm -rf "$OUT"' EXIT

for src in "$POLICY" "$TOKEN" "$HOLD" "$GATE"; do
  [ -f "$src" ] || { echo "cooldown source missing: $src" >&2; exit 2; }
done
swiftc -o "$OUT/cooldown-tests" "$POLICY" "$TOKEN" "$HOLD" "$GATE" "$HERE/fullscreen-ad-cooldown-tests/main.swift" || {
  echo "compile failed" >&2; exit 2; }
[ -x "$OUT/cooldown-tests" ] || { echo "no test binary produced" >&2; exit 2; }
"$OUT/cooldown-tests"
