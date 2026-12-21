#!/usr/bin/env bash
# Wave 146: the TRUE 60-minute first hour of a fresh profile, by finger (tests/test_w146_first_hour.gd with W146_HOUR_SEC=3600). Headless, 3x fast: about 25 minutes.
#   tools/w146_first_hour.sh <out_dir> [game seconds, default 3600]
# Output: <out>/hour.log (the whole run), <out>/hour_timeline.txt (one line per job, drive, goals look and 5-minute stamp), <out>/hour_summary.txt (checks, script errors,
# leak lines). Exit 0 only when RESULT is PASS, the process ended cleanly and the log has no SCRIPT ERROR.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:?out dir}")"
SEC="${2:-3600}"
BIN="$(tools/get_godot.sh)"
mkdir -p "$OUT"
W146_HOUR_SEC="$SEC" W146_HOUR_OUT="$OUT" XDG_DATA_HOME="$OUT/.xdg" flock "${W146_LOCK:-/tmp/w137_godot.lock}" timeout "${W146_TIMEOUT:-3400}" "$BIN" --headless --path . res://tests/runner.tscn -- \
  --test=res://tests/test_w146_first_hour.gd --timeout=3300 > "$OUT/hour.log" 2>&1
rc=$?
rm -rf "$OUT/.xdg"
{
  echo "w146 first hour: $SEC game seconds, exit $rc"
  grep -E '^(ok|FAIL):|^RESULT' "$OUT/hour.log"
  echo "SCRIPT ERROR lines: $(grep -c 'SCRIPT ERROR' "$OUT/hour.log" || true)"
  echo "leaked at exit lines: $(grep -c 'leaked at exit' "$OUT/hour.log" || true)"
  echo "still in use at exit lines: $(grep -c 'still in use at exit' "$OUT/hour.log" || true)"
} > "$OUT/hour_summary.txt"
cat "$OUT/hour_summary.txt"
if [ "$rc" != 0 ] || ! grep -q '^RESULT: PASS' "$OUT/hour.log" || grep -q 'SCRIPT ERROR' "$OUT/hour.log"; then exit 1; fi
exit 0
