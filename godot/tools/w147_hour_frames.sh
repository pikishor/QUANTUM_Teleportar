#!/usr/bin/env bash
# Wave 147: the 60-minute fresh-profile first hour WITH FRAMES (tests/test_w146_first_hour.gd, W146_HOUR_SEC=3600, W147_HOUR_FRAMES). The same test as
# tools/w146_first_hour.sh, on the real renderer (Vulkan Mobile on software Vulkan under xvfb, a phone's 844x390) with the render loop off except for the frames that
# are saved: the title, every 5-minute stamp, every job's result card, every fourth drive, the end. No limit of the hour's checks is changed.
#   tools/w147_hour_frames.sh <out_dir> [game seconds, default 3600]
# Output: <out>/hour.log, hour_timeline.txt, hour_summary.txt, frames/hour_NNN_mMM_<what>.jpg, frames/contact_sheet.jpg (when python3-pil is there).
# Exit 0 only when RESULT is PASS, the process ended cleanly, the log has no SCRIPT ERROR and at least one frame was saved.
# CI: the job `first-hour` of .github/workflows/ci.yml runs this inside the 45-minute job limit every shard has (measured here: see docs/sprint/progress/w147-proof-store.md).
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:?out dir}")"
SEC="${2:-3600}"
BIN="$(tools/get_godot.sh)"
mkdir -p "$OUT/frames"
rm -f "$OUT"/frames/*.jpg
START=$(date +%s)
W146_HOUR_SEC="$SEC" W146_HOUR_OUT="$OUT" W147_HOUR_FRAMES="$OUT/frames" XDG_DATA_HOME="$OUT/.xdg" flock "${W146_LOCK:-/tmp/w137_godot.lock}" timeout "${W147_TIMEOUT:-2580}" \
  xvfb-run -a -s "-screen 0 844x390x24" "$BIN" --rendering-driver vulkan --rendering-method mobile --resolution 844x390 --path . res://tests/runner.tscn -- \
  --test=res://tests/test_w146_first_hour.gd --timeout=2520 > "$OUT/hour.log" 2>&1
rc=$?
rm -rf "$OUT/.xdg"
n=$(ls "$OUT"/frames/hour_*.jpg 2>/dev/null | wc -l)
if [ "$n" -gt 0 ] && python3 -c "import PIL" 2>/dev/null; then
  python3 -I - "$OUT/frames" <<'PY' || true
import glob, os, sys
from PIL import Image
d = sys.argv[1]
files = sorted(glob.glob(os.path.join(d, "hour_*.jpg")))
cols = 4
tw, th = 422, 195
rows = (len(files) + cols - 1) // cols
sheet = Image.new("RGB", (cols * tw, rows * th), (12, 12, 16))
for i, f in enumerate(files):
    sheet.paste(Image.open(f).convert("RGB").resize((tw, th)), ((i % cols) * tw, (i // cols) * th))
sheet.save(os.path.join(d, "contact_sheet.jpg"), quality=82)
print("contact sheet: %d frames" % len(files))
PY
fi
{
  echo "w147 first hour with frames: $SEC game seconds, exit $rc, $(( $(date +%s) - START )) wall s (the wait for the lock included), $n frames"
  grep -a -E '^(ok|FAIL):|^RESULT' "$OUT/hour.log"
  echo "SCRIPT ERROR lines: $(grep -a -c 'SCRIPT ERROR' "$OUT/hour.log" || true)"
  echo "leaked at exit lines: $(grep -a -c 'leaked at exit' "$OUT/hour.log" || true)"
  echo "still in use at exit lines: $(grep -a -c 'still in use at exit' "$OUT/hour.log" || true)"
} > "$OUT/hour_summary.txt"
cat "$OUT/hour_summary.txt"
# the timeline (every job: done or dropped and why, the drives, the stamps) goes into the CI log too: the artifact alone did not say why a run was short of jobs
if [ -f "$OUT/hour_timeline.txt" ]; then echo "--- timeline ---"; cat "$OUT/hour_timeline.txt"; fi
if [ "$rc" != 0 ] || [ "$n" -lt 1 ] || ! grep -a -q '^RESULT: PASS' "$OUT/hour.log" || grep -a -q 'SCRIPT ERROR' "$OUT/hour.log"; then exit 1; fi
exit 0
