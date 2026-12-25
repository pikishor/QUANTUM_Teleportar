#!/usr/bin/env bash
# Wave 149 (speed): the SAME staged view of tools/perf_report.sh at 844x390 on LOW, MED and HIGH, once with the old windows of the city's prop families (the whole
# disc around the camera, W149V_OLD=1) and once with the windows that follow the lens (scripts/world/city_stream.gd view_on). The picture runs end after the third
# frame, before the bot's own measurement: the numbers come from tools/perf_report.sh without PERF_SHOTS. Writes the frames side by side: <out>/<tier>_old_new.jpg (left old, right new) and <out>/frames.txt with the number of pixels that differ.
# The traffic, the people and the weather move by their own clocks, so two runs of the SAME code differ too: "noise" is new against a second new run.
#   tools/w149_view_frames.sh <out_dir> [tiers]      default "0 1 2"
# Each run of the game takes the shared machine's lock by itself and for itself only.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:?out dir}")"; shift
TIERS="${*:-0 1 2}"
RAW="${W149_RAW:-$OUT/.raw}"
LOCK="${W149_LOCK:-/tmp/w137_godot.lock}"
mkdir -p "$OUT" "$RAW"
: > "$OUT/frames.txt"
for q in $TIERS; do
  for mode in old new new2; do
    [ "$mode" = new2 ] && [ "$q" != "${W149_NOISE_TIER:-1}" ] && continue
    env_old=""; [ "$mode" = old ] && env_old=1
    W149V_OLD="$env_old" PERF_RES=844x390 PERF_AIR=0 PERF_SHOTS="$RAW/${mode}" flock "$LOCK" tools/perf_report.sh "$q" 2>&1 | grep -c "^SHOT_SAVED" | sed "s/^/[$mode tier $q] frames saved: /" | tee -a "$OUT/frames.txt"
  done
done
python3 -I - "$RAW" "$OUT" $TIERS <<'PY' | tee -a "$OUT/frames.txt"
import glob, os, sys
from PIL import Image, ImageChops
raw, out, tiers = sys.argv[1], sys.argv[2], sys.argv[3:]
names = {"0": "low", "1": "med", "2": "high"}
def frames(mode, q):
    return sorted(glob.glob(os.path.join(raw, "%s_q%s*.png" % (mode, q))))
def differ(a, b):
    d = ImageChops.difference(a.convert("RGB"), b.convert("RGB")).convert("L")
    h = d.histogram()
    return sum(h[25:]), a.size[0] * a.size[1]
for q in tiers:
    o, n, n2 = frames("old", q), frames("new", q), frames("new2", q)
    for i, (fo, fn) in enumerate(zip(o, n)):
        a, b = Image.open(fo), Image.open(fn)
        dn, tot = differ(a, b)
        noise = differ(b, Image.open(n2[i]))[0] if i < len(n2) else -1
        sheet = Image.new("RGB", (a.size[0] * 2 + 6, a.size[1]), (255, 0, 255))
        sheet.paste(a.convert("RGB"), (0, 0)); sheet.paste(b.convert("RGB"), (a.size[0] + 6, 0))
        name = "%s_%d_old_new.jpg" % (names.get(q, q), i)
        sheet.save(os.path.join(out, name), quality=88)
        ntxt = "%d (%.2f %%)" % (noise, 100.0 * noise / tot) if noise >= 0 else "not filmed for this tier"
        print("FRAMES %s: %d of %d pixels differ by more than 24/255 old against new (%.2f %%); new against a second new run: %s" % (name, dn, tot, 100.0 * dn / tot, ntxt))
PY
[ -n "${W149_KEEP_RAW:-}" ] || rm -rf "$RAW"
