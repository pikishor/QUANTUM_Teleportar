#!/usr/bin/env bash
# Wave 147: the TABLET and APPLE store screenshot sets, from real frames of the current game rendered AT the store's own size (never an upscale of a phone frame).
# Two launches of the real game a set, HIGH tier:
#   city   tests/bot_w146_world_hero.gd (HUD off): the night market under its lantern row at dusk and at noon, a cafe terrace, the street at dusk, the avenue, the hero aiming
#   hud    tests/bot_visual_qa.gd with --touch (the PHONE HUD, as the store wants gameplay to look on a touch device): the car and the boss fight
#   godot/tools/release/store_sets_w147.sh                       play_tablet apple_6_9 apple_ipad_13 (the sets a first submission needs beside play_phone)
#   godot/tools/release/store_sets_w147.sh apple_6_5             one set (or several)
#   STORE_PARTS=city (or hud)   STORE_OUT=<dir>   QUALITY=2
# Sets (landscape):
#   play_tablet    2560x1440   Google Play 10 inch tablet (16:9)
#   apple_6_9      2868x1320   App Store, iPhone 6.9 inch (the one required iPhone size; App Store Connect scales it down for the smaller phones)
#   apple_6_5      2778x1284   App Store, iPhone 6.5 inch (optional once 6.9 is there)
#   apple_ipad_13  2752x2064   App Store, iPad 13 inch (needed while the iOS preset supports iPad)
# Files: docs/store/screenshots/<set>/NN_<view>.jpg, JPEG quality 92 (both stores take JPEG; a set of PNG at these sizes is 45 MB, the JPEG set about 8), exact size,
# no alpha. Every frame is checked: exact size and a real picture (2000 or more colours in a 320 px thumbnail); a failed frame is not written and the script exits 1.
# Software Vulkan needs several minutes a launch at these sizes.
set -uo pipefail
cd "$(dirname "$0")/../.."
declare -A SIZE=([play_tablet]=2560x1440 [apple_6_9]=2868x1320 [apple_6_5]=2778x1284 [apple_ipad_13]=2752x2064)
CITY_VIEWS="${STORE_CITY_VIEWS:-market_dusk,terrace_noon,street_dusk,avenue_noon,market_noon,aim_fire}"
HUD_SPOTS="${STORE_HUD_SPOTS:-car,boss}"
PARTS="${STORE_PARTS:-city hud}"
OUT="$(realpath -m "${STORE_OUT:-../docs/store/screenshots}")"
LOCK="${W146_LOCK:-/tmp/w137_godot.lock}"
SETS=("$@"); [ "${#SETS[@]}" -gt 0 ] || SETS=(play_tablet apple_6_9 apple_ipad_13)
bad=0
for set in "${SETS[@]}"; do
  res="${SIZE[$set]:-}"
  [ -n "$res" ] || { echo "store_sets_w147: unknown set '$set' (sets: ${!SIZE[*]})" >&2; exit 2; }
  dir="$OUT/$set"; raw="$dir/.raw147"
  rm -rf "$raw"; mkdir -p "$raw/city" "$raw/hud"
  echo "store_sets_w147: $set at $res ($PARTS)"
  t0=$(date +%s)
  if [[ " $PARTS " == *" city "* ]]; then
    ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT="${BOT_TIMEOUT:-3000}" BOT_RES="$res" QUALITY="${QUALITY:-2}" W144_OUT="$raw/city" W144_TAG="store" W144_VIEWS="$CITY_VIEWS" \
      flock "$LOCK" tools/bot.sh res://tests/bot_w146_world_hero.gd "$raw/.seq" 100000 1 2>&1 | grep -E "W144SHOT|SCRIPT ERROR|SHADER ERROR"
  fi
  if [[ " $PARTS " == *" hud "* ]]; then
    VQA_OUT="$raw/hud" VQA_SPOTS="$HUD_SPOTS" BOT_FASTEXIT=1 BOT_TIMEOUT="${BOT_TIMEOUT:-3000}" BOT_RES="$res" QUALITY="${QUALITY:-2}" BOT_USER_ARGS="--touch" \
      flock "$LOCK" tools/bot.sh res://tests/bot_visual_qa.gd "$raw/.seq" 100000 1 2>&1 | grep "^VQA" | tee "$raw/hud/log.txt"
  fi
  python3 -I - "$raw" "$dir" "$res" "$CITY_VIEWS" "$HUD_SPOTS" "$PARTS" <<'PY' || bad=1
import glob, os, sys
from PIL import Image
raw, out, res, views, spots, parts = sys.argv[1:7]
w, h = (int(x) for x in res.split("x"))
bad = 0
jobs = []
if "city" in parts.split():
    for n, v in enumerate(views.split(","), 1):
        hits = glob.glob(os.path.join(raw, "city", "*_%s.png" % v))
        jobs.append(("%02d_%s.jpg" % (n, v), hits[0] if hits else None, None))
if "hud" in parts.split():
    verdict = {}
    log = os.path.join(raw, "hud", "log.txt")
    if os.path.isfile(log):
        for l in open(log):
            r = l.split()
            if len(r) > 2 and r[0] == "VQA" and r[2] in ("PASS", "FAIL"):
                verdict[r[1]] = r[2]
    for n, sp in enumerate(spots.split(","), 21):
        src = os.path.join(raw, "hud", sp + ".png")
        jobs.append(("%02d_hud_%s.jpg" % (n, sp), src if os.path.isfile(src) else None, verdict.get(sp, "?")))
for name, src, v in jobs:
    if src is None:
        print("store_sets_w147: FAIL %s was not captured" % name); bad = 1; continue
    img = Image.open(src).convert("RGB")
    colours = len(img.resize((320, int(320 * h / w))).getcolors(maxcolors=200000) or [])
    if img.size != (w, h) or colours < 2000 or v == "FAIL":
        print("store_sets_w147: FAIL %s is %dx%d with %d colours, visual check %s (needs %dx%d, a real picture)" % (name, img.size[0], img.size[1], colours, v, w, h)); bad = 1; continue
    img.save(os.path.join(out, name), quality=92, optimize=True, subsampling=0)
    print("store_sets_w147: ok   %s %dx%d RGB JPEG, %d colours in the thumbnail" % (name, w, h, colours))
sys.exit(bad)
PY
  rm -rf "$raw"
  echo "store_sets_w147: $set took $(( $(date +%s) - t0 )) s (the wait for the lock included)"
done
[ "$bad" = 0 ] && echo "store_sets_w147: done, $OUT" || echo "store_sets_w147: finished with failures" >&2
exit "$bad"
