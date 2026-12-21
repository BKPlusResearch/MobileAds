#!/bin/bash
# tracking-audit.sh [-v] <repo-path> <app-code>
#
# SwiftLint-style lint of Firebase event names (docs/tracking-standard.md).
# Runs as an Xcode Run Script build phase and as a CLI with the same rules:
#
#   "${PODS_ROOT}/MobileAds/scripts/tracking-audit.sh" "${SRCROOT}" iosNNN
#
# Output (Xcode shows it on the line):
#   <abs-file>:<line>: error: <name> — <reason>
#   <abs-file>:<line>: warning: <name> — <reason>
#   SUMMARY events=<n> errors=<n> warnings=<n> skipped_files=<n> disabled_lines=<n> estimate=<n>
# -v also prints "note:" lines for skipped files and disabled lines.
# Exit: 0 clean, 1 errors (fails the build), 2 bad usage. Warnings never fail.
#
# Scope: *.swift literals plus the tracking plan (docs/event-tracking.md or
# docs/tracking-plan.md). Skipped: Pods, build, DerivedData, .build, directories
# named *Tests, files named *AdUnit* or *ProductID*, comment lines.
# Disable a line that is not an event name:
#   // tracking-lint:disable:next <reason>   (line before)
#   // tracking-lint:disable:this <reason>   (same line)
# Needs only stock macOS /bin/bash 3.2, BSD find/awk/sed/grep.

usage() {
  echo "usage: $(basename "$0") [-v] <repo-path> <app-code>" >&2
  echo "  e.g. $(basename "$0") ~/work_space/BKPlus/ios002-santa-call-message ios002" >&2
}

export LC_ALL=C
VERBOSE=0
if [ "$1" = "-v" ]; then VERBOSE=1; shift; fi
if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then usage; exit 2; fi
if [ ! -d "$1" ]; then
  echo "error: repo path is not a directory: $1" >&2; usage; exit 2
fi
case "$2" in
  *[!a-z0-9]*) echo "error: app-code must match [a-z0-9]+: $2" >&2; usage; exit 2 ;;
esac
REPO=$(cd "$1" && pwd) || exit 2
CODE=$2

TMP=$(mktemp -d "${TMPDIR:-/tmp}/tracking-lint.XXXXXX") || exit 2
trap 'rm -rf "$TMP"' EXIT
RECORDS="$TMP/records"
: > "$RECORDS"

# ---- shared awk: rules applied to one event name -------------------------------
cat > "$TMP/rules.awk" <<'AWK'
function init_rules(   n, i) {
  n = split("view back close next skip click select swipe toggle change claim unlock launch resume start complete success fail cancel show show_fail purchase request load load_fail", A, " ")
  nact = n
  # The only {app}_ad_* names, all fired by the MobileAds pod.
  m = split("aoa_request aoa_load aoa_load_fail inter_request inter_load inter_load_fail reward_request reward_load reward_load_fail reward_show_fail reward_close reward_inter_request reward_inter_load reward_inter_load_fail reward_inter_show_fail reward_inter_close", P, " ")
  for (i = 1; i <= m; i++) pod_ad[P[i]] = 1
}
# emit(kind, file, line, text): kind E/W
function emit(kind, file, line, text) { printf "%s\t%s\t%s\t%s\n", kind, file, line, text }
function has_action(name,   i) {
  for (i = 1; i <= nact; i++) {
    if (length(name) > length(A[i]) && substr(name, length(name) - length(A[i])) == "_" A[i]) return 1
  }
  return 0
}
function ends_with(s, suf) { return length(s) >= length(suf) && substr(s, length(s) - length(suf) + 1) == suf }
function in_ad(name) { return index(name, "_aoa_") || index(name, "_inter_") }
# {app}_ad_* is fired by the pod only. Swift literals are always an error; the tracking plan may
# document the pod names. AdMob logs ad clicks, impressions and rewards; native and banner are not tracked.
function check_ad(name, file, line, rest) {
  if (src == "swift") { emit("E", file, line, name " — {app}_ad_* events are fired by the MobileAds pod; do not log them in the app"); return 1 }
  if (rest in pod_ad) return 0
  emit("E", file, line, name " — not a pod ad event (AdMob logs clicks, impressions and rewards; native and banner are not tracked)"); return 1
}
function check_name(name, file, line,   p, prefix, e) {
  e = 0
  p = index(name, "_")
  prefix = (p > 0) ? substr(name, 1, p - 1) : name
  if (prefix != code) { emit("E", file, line, name " — prefix \"" prefix "\" is not \"" code "\""); e = 1 }
  if (name !~ /^[a-z0-9_]+$/) { emit("E", file, line, name " — characters outside [a-z0-9_]"); e = 1 }
  if (length(name) > 40) { emit("E", file, line, name " — length " length(name) " exceeds 40"); e = 1 }
  if (substr(name, p + 1, 3) == "ad_") {
    # Not counted as an event: the 16 pod names are already in the estimate.
    return check_ad(name, file, line, substr(name, p + 4)) || e
  }
  if (name ~ /_(tap|open|impression|dismiss)$/) { emit("E", file, line, name " — forbidden action suffix"); e = 1 }
  else if (index(name, "_click_") || index(name, "_tap_") || index(name, "_open_")) {
    emit("E", file, line, name " — forbidden infix _click_/_tap_/_open_ (use {target}_click)"); e = 1
  }
  else if (!has_action(name)) { emit("E", file, line, name " — action is not in the allowed list"); e = 1 }
  if (ends_with(name, "_request") || ends_with(name, "_load") || ends_with(name, "_load_fail")) {
    emit("E", file, line, name " — request/load/load_fail belong to {app}_ad_* only"); e = 1
  }
  if ((index(name, "_aoa_") || index(name, "_inter_")) && !(ends_with(name, "_show") || ends_with(name, "_close") || ends_with(name, "_show_fail"))) {
    emit("E", file, line, name " — AOA/inter action must be show, close or show_fail"); e = 1
  }
  if ((ends_with(name, "_show") || ends_with(name, "_show_fail")) && !in_ad(name)) {
    emit("E", file, line, name " — show is only for ads; use view"); e = 1
  }
  if (!(name in seen)) { seen[name] = 1; printf "N\t%s\n", name }
  return e
}
AWK

# ---- per-file Swift scan -----------------------------------------------------
cat > "$TMP/swift.awk" <<'AWK'
# Scans one Swift file. Vars: code, file (absolute).
function scan(s,   i, n, c, inq, esc, cur) {
  nl = 0; codepart = s; cmt = ""; inq = 0; esc = 0; cur = ""
  n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (inq) {
      if (esc) { cur = cur c; esc = 0 }
      else if (c == "\\") { cur = cur c; esc = 1 }
      else if (c == "\"") { inq = 0; lits[++nl] = cur; cur = "" }
      else cur = cur c
    } else {
      if (c == "\"") { inq = 1; cur = "" }
      else if (c == "/" && substr(s, i + 1, 1) == "/") { codepart = substr(s, 1, i - 1); cmt = substr(s, i); break }
    }
  }
}
function reason_of(text, marker,   r) {
  r = substr(text, index(text, marker) + length(marker))
  gsub(/^[ \t]+/, "", r); gsub(/[ \t]+$/, "", r)
  return r
}
function screen_literal(screen) {
  if (length(screen) > 14) emit("E", file, FNR, screen " — screen code length " length(screen) " exceeds 14")
  if (!(screen in scr)) { scr[screen] = 1; printf "S\t%s\n", screen }
}
BEGIN { init_rules() }
{
  line = $0
  t = line; sub(/^[ \t]+/, "", t)
  if (in_ml) { if (index(line, "\"\"\"")) in_ml = 0; next }
  if (index(line, "\"\"\"")) { n3 = gsub(/"""/, "&", line); if (n3 % 2 == 1) in_ml = 1; next }
  if (in_block) { if (index(line, "*/")) in_block = 0; next }
  if (t == "") next
  if (substr(t, 1, 2) == "/*") { if (!index(t, "*/")) in_block = 1; next }
  if (substr(t, 1, 2) == "//") {
    if (index(t, "tracking-lint:disable:next")) {
      r = reason_of(t, "tracking-lint:disable:next")
      if (r == "") emit("E", file, FNR, "tracking-lint:disable:next — marker without a reason")
      else dis_next = 1
    } else if (index(t, "tracking-lint:disable:this")) {
      if (reason_of(t, "tracking-lint:disable:this") == "") emit("E", file, FNR, "tracking-lint:disable:this — marker without a reason")
    }
    next
  }
  dis = dis_next; dis_next = 0
  scan(line)
  if (index(cmt, "tracking-lint:disable:this")) {
    if (reason_of(cmt, "tracking-lint:disable:this") == "") emit("E", file, FNR, "tracking-lint:disable:this — marker without a reason")
    else dis = 1
  }
  if (dis) {
    printf "D\t%s\t%d\n", file, FNR
    if (codepart ~ /(logEvent\(|\.track\(|(^|[^A-Za-z0-9_])log\()/) emit("E", file, FNR, "tracking-lint:disable — marker on a line that logs an event")
    next
  }
  # source passed as "unknown"
  if (codepart ~ /(^|[^A-Za-z0-9_])source"?[ \t]*[:=][^,)]*("unknown"|\.unknown([^A-Za-z0-9_]|$))/)
    emit("E", file, FNR, "source — \"unknown\" passed as source")
  # Firebase send gate
  if (codepart ~ /setAnalyticsCollectionEnabled\([ \t]*true/)
    emit("E", file, FNR, "setAnalyticsCollectionEnabled(true) — use FirebaseLogger.configureFirebase()")
  if (codepart ~ /FirebaseApp\.configure\(\)/)
    emit("E", file, FNR, "FirebaseApp.configure() — use FirebaseLogger.configureFirebase()")
  # screen code literals
  s = codepart
  while (match(s, /(enter|trackedScreen)\("[^"]*"/)) {
    m = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
    sc = m; sub(/^[a-zA-Z]+\("/, "", sc); sub(/"$/, "", sc)
    if (sc != "" && sc !~ /\\\(/) screen_literal(sc)
  }
  s = codepart
  while (match(s, /track\(screen:[ \t]*"[^"]*"/)) {
    m = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
    sc = m; sub(/^track\(screen:[ \t]*"/, "", sc); sub(/"$/, "", sc)
    if (sc != "" && sc !~ /\\\(/) screen_literal(sc)
  }
  # pod-composed names: action literal budget and allowed list
  s = codepart
  while (match(s, /TrackedButton\("[^"]*"/)) {
    m = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
    tg = m; sub(/^TrackedButton\("/, "", tg); sub(/"$/, "", tg)
    if (length(code) + 1 + 14 + 1 + length(tg) + 6 > 40)
      emit("W", file, FNR, "TrackedButton(\"" tg "\") — name exceeds 40 characters when the screen code has 14")
  }
  s = codepart
  while (match(s, /(^|[^A-Za-z0-9_])track\("[^"]*"/)) {
    m = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
    ac = m; sub(/^[^t]*track\("/, "", ac); sub(/"$/, "", ac)
    if (ac == "" || ac ~ /\\\(/) continue
    probe = "x_" ac
    if (length(code) + 1 + 14 + 1 + length(ac) > 40)
      emit("W", file, FNR, "track(\"" ac "\") — name exceeds 40 characters when the screen code has 14")
    if (!has_action(probe) || index(probe, "_click_") || index(probe, "_tap_") || index(probe, "_open_"))
      emit("E", file, FNR, "track(\"" ac "\") — action is not in the allowed list")
  }
  # event-name literals
  for (k = 1; k <= nl; k++) {
    lit = lits[k]
    cand = (lit ~ /^(ios|app)[0-9][0-9][0-9]_/) || index(lit, code "_") == 1
    if (!cand) continue
    if (index(lit, "\\(")) { emit("W", file, FNR, lit " — runtime-composed name, not checked"); continue }
    check_name(lit, file, FNR)
  }
}
AWK

# ---- tracking plan scan --------------------------------------------------------
cat > "$TMP/plan.awk" <<'AWK'
BEGIN { init_rules(); col = 0 }
!/^[ \t]*\|/ { col = 0 }
/^[ \t]*\|/ {
  nf = split($0, cells, "|")
  # header row: find the "Mã" column
  for (i = 2; i < nf; i++) {
    h = cells[i]; gsub(/^[ \t]+|[ \t]+$/, "", h)
    if (h == "Mã" || h == "Ma" || h == "Code") col = i
  }
  if (col > 0 && $0 !~ /^[ \t]*\|[ \t:-]+\|/ ) {
    v = cells[col]; gsub(/[ \t`]/, "", v)
    if (v != "" && v != "Mã" && v != "Ma" && v != "Code") {
      if (length(v) > 14) emit("E", file, NR, v " — screen code length " length(v) " exceeds 14")
      if (!(v in scr)) { scr[v] = 1; printf "S\t%s\n", v }
    }
  }
  for (i = 2; i < nf; i++) {
    cell = cells[i]
    while (match(cell, /`[a-z]+[0-9][0-9][0-9]_[^`]*`/)) {
      tok = substr(cell, RSTART + 1, RLENGTH - 2)
      cell = substr(cell, RSTART + RLENGTH)
      if (tok ~ /[{}|]/) continue
      check_name(tok, file, NR)
    }
  }
}
AWK

# ---- collect files --------------------------------------------------------------
cd "$REPO" || exit 2
ALL="$TMP/all-files"
find . \( -name Pods -o -name build -o -name DerivedData -o -name .build -o -name .git \) -prune \
  -o -type f -name '*.swift' -print | sort > "$ALL"
SCAN="$TMP/scan-files"; : > "$SCAN"
SKIPPED=0
while IFS= read -r f; do
  base=${f##*/}
  skip=0
  case "$f" in */*Tests/*) skip=1 ;; esac
  case "$base" in *AdUnit*|*ProductID*) skip=1 ;; esac
  if [ $skip -eq 1 ]; then
    SKIPPED=$((SKIPPED + 1))
    [ $VERBOSE -eq 1 ] && echo "note: skipped $REPO/${f#./}" >> "$TMP/notes"
  else
    echo "$f" >> "$SCAN"
  fi
done < "$ALL"

while IFS= read -r f; do
  abs="$REPO/${f#./}"
  awk -v code="$CODE" -v src=swift -v file="$abs" -f "$TMP/rules.awk" -f "$TMP/swift.awk" "$f" >> "$RECORDS"
done < "$SCAN"

for plan in docs/event-tracking.md docs/tracking-plan.md; do
  [ -f "$plan" ] || continue
  awk -v code="$CODE" -v src=plan -v file="$REPO/$plan" -f "$TMP/rules.awk" -f "$TMP/plan.awk" "$plan" >> "$RECORDS"
done

# ---- report ---------------------------------------------------------------------
awk -F'\t' -v skipped="$SKIPPED" -v verbose="$VERBOSE" -v notes="$TMP/notes" '
  $1 == "E" { printf "%s:%s: error: %s\n", $2, $3, $4; errors++; next }
  $1 == "W" { printf "%s:%s: warning: %s\n", $2, $3, $4; warns++; next }
  $1 == "N" { if (!($2 in ev)) { ev[$2] = 1; events++ } next }
  $1 == "S" { if (!($2 in sc)) { sc[$2] = 1; screens++ } next }
  $1 == "D" { disabled++; if (verbose == 1) printf "note: disabled %s:%s\n", $2, $3; next }
  END {
    # + 16: the {app}_ad_* names the pod fires, which no app literal names.
    estimate = events + screens * 7 + 16
    if (estimate > 400) { printf "warning: estimated %d event names (literals + screens x 7 + 16 pod ad names) exceed 400, 80%% of the Firebase cap of 500\n", estimate; warns++ }
    if (verbose == 1) { while ((getline l < notes) > 0) print l }
    printf "SUMMARY events=%d errors=%d warnings=%d skipped_files=%d disabled_lines=%d estimate=%d\n", events, errors, warns, skipped, disabled, estimate
    exit (errors > 0) ? 1 : 0
  }' "$RECORDS"
