#!/usr/bin/env bash
# Store screenshots at the sizes the stores ask for (w140). Renders the real game (HIGH tier, the PHONE HUD: --touch, never the keyboard hints of the desktop
# build, which a store would reject on a phone listing) at each size, one PNG per spot, with the visual-QA bot
# (tests/bot_visual_qa.gd: it puts the hero at fixed places, the same ones docs/shots/ shows), then checks every file: exact size, 24-bit RGB with no alpha.
#   godot/tools/release/store_shots.sh                 every set, into docs/store/screenshots/<set>/NN_<spot>.png
#   godot/tools/release/store_shots.sh play_phone      one set (or several names)
#   STORE_SPOTS=title,car  STORE_OUT=/some/dir  QUALITY=2  to change the spots, the folder or the tier
# Sets (landscape):
#   play_phone     1920x1080   Google Play phone (16:9; Play takes 320 to 3840 px a side and at most 2:1, 2 to 8 shots)
#   play_tablet    2560x1440   Google Play 10 inch tablet
#   apple_6_9      2868x1320   App Store, iPhone 6.9 inch (the required iPhone set)
#   apple_6_5      2778x1284   App Store, iPhone 6.5 inch
#   apple_ipad_13  2752x2064   App Store, iPad 13 inch (needed while the iOS preset supports iPad)
# Needs xvfb and a software or real Vulkan driver, as tools/bot.sh does. A large set takes several minutes on a software renderer.
# A spot that the visual check FAILS (black frame, flat rectangle) is reported and makes the script exit 1: do not upload it.
set -uo pipefail
cd "$(dirname "$0")/../.."
declare -A SIZE=([play_phone]=1920x1080 [play_tablet]=2560x1440 [apple_6_9]=2868x1320 [apple_6_5]=2778x1284 [apple_ipad_13]=2752x2064)
ORDER=(play_phone play_tablet apple_6_9 apple_6_5 apple_ipad_13)
# One contract only (boss): starting a second one puts "CONTRACT FAILED  ABANDONED" from the first over the next frame.
# No title spot: the bot switches to the menu state directly, which leaves the touch controls drawn behind the title (the real title does not show them).
SPOTS="${STORE_SPOTS:-street_ne,car,boss,district_towers,district_market,roofs_market,sky_dusk,rain}"
OUT="$(realpath -m "${STORE_OUT:-../docs/store/screenshots}")"
SETS=("$@"); [ "${#SETS[@]}" -gt 0 ] || SETS=("${ORDER[@]}")
if [ "${1:-}" = "--list" ]; then for s in "${ORDER[@]}"; do echo "$s ${SIZE[$s]}"; done; exit 0; fi
bad=0
for set in "${SETS[@]}"; do
  res="${SIZE[$set]:-}"
  [ -n "$res" ] || { echo "store_shots: unknown set '$set' (sets: ${ORDER[*]})" >&2; exit 2; }
  dir="$OUT/$set"; raw="$dir/.raw"
  rm -rf "$raw"; mkdir -p "$raw"
  echo "store_shots: $set at $res"
  VQA_OUT="$raw" VQA_SPOTS="$SPOTS" BOT_FASTEXIT=1 BOT_TIMEOUT="${BOT_TIMEOUT:-2400}" BOT_RES="$res" QUALITY="${QUALITY:-2}" BOT_USER_ARGS="--touch" \
    tools/bot.sh res://tests/bot_visual_qa.gd "$raw/_seq" 100000 1 | grep "^VQA" | tee "$raw/log.txt"
  python3 -I - "$raw" "$dir" "$res" "$SPOTS" <<'PY' || bad=1
import os, sys
from PIL import Image
raw, out, res, spots = sys.argv[1:5]
w, h = (int(x) for x in res.split("x"))
log = [l.split() for l in open(os.path.join(raw, "log.txt")) if l.startswith("VQA ")]
verdict = {r[1]: r[2] for r in log if len(r) > 2 and r[2] in ("PASS", "FAIL")}
bad = 0
for n, spot in enumerate(spots.split(","), 1):
    src = os.path.join(raw, spot + ".png")
    name = "%02d_%s.png" % (n, spot)
    if not os.path.isfile(src):
        print("store_shots: FAIL %s was not captured" % name)
        bad = 1
        continue
    img = Image.open(src)
    pw, ph = img.size
    if (pw, ph) != (w, h):
        print("store_shots: FAIL %s is %dx%d, the set needs %dx%d" % (name, pw, ph, w, h))
        bad = 1
        continue
    img.convert("RGB").save(os.path.join(out, name), optimize=True)     # PNG, lossless; RGB because the stores refuse an alpha channel
    v = verdict.get(spot, "?")
    if v != "PASS":
        bad = 1
    print("store_shots: %s %s %dx%d RGB%s" % ("ok  " if v == "PASS" else "FAIL", name, pw, ph, "" if v == "PASS" else " (the visual check did not pass this frame: look at it before any upload)"))
sys.exit(bad)
PY
  rm -rf "$raw"
done
[ "$bad" = 0 ] && echo "store_shots: done, $OUT" || echo "store_shots: finished with failures" >&2
exit "$bad"
