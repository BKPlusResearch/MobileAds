#!/bin/bash
# Compiles AnalyticsNameValidator.swift with the standalone cases in
# analytics-name-validator-tests/main.swift and runs them. Non-zero on any failed case
# or a failed compile.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
SRC="$HERE/../MobileAds/FirebaseLogger/AnalyticsNameValidator.swift"
OUT=$(mktemp -d "${TMPDIR:-/tmp}/validator-tests.XXXXXX") || exit 2
trap 'rm -rf "$OUT"' EXIT

[ -f "$SRC" ] || { echo "validator source missing: $SRC" >&2; exit 2; }
swiftc -o "$OUT/validator-tests" "$SRC" "$HERE/analytics-name-validator-tests/main.swift" || {
  echo "compile failed" >&2; exit 2; }
[ -x "$OUT/validator-tests" ] || { echo "no test binary produced" >&2; exit 2; }
"$OUT/validator-tests"
