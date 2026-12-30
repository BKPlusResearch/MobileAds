#!/bin/bash
# Compiles the AppsFlyer transaction rules with the standalone cases in
# appsflyer-transaction-policy-tests/main.swift and runs them. Non-zero on any failed
# case or a failed compile.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
POLICY="$HERE/../MobileAds/AppsFlyer/AppsFlyerTransactionPolicy.swift"
OUT=$(mktemp -d "${TMPDIR:-/tmp}/appsflyer-policy-tests.XXXXXX") || exit 2
trap 'rm -rf "$OUT"' EXIT

[ -f "$POLICY" ] || { echo "policy source missing: $POLICY" >&2; exit 2; }
swiftc -o "$OUT/tests" "$POLICY" "$HERE/appsflyer-transaction-policy-tests/main.swift" || {
  echo "compile failed" >&2; exit 2; }
"$OUT/tests"
