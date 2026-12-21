#!/usr/bin/env bash
# Wave 146 store frames of the CURRENT city (the wave 145 SKYWAY, day light and haze), from the real game at a store size, HUD off: tests/bot_w145_city_world.gd, the bot
# that made the scorer's 844x390 city frames, run at 1920x1080 on HIGH. Adds to the Play phone set (the 8 HUD frames of store_shots.sh stay) and gives the feature graphic
# its real frame.
#   godot/tools/release/store_shots_w146.sh            docs/store/screenshots/play_phone/09_skyway_noon.png ... 12_street_dusk.png, docs/store/art/keyframe_1920x1080.png,
#                                                      then make_store_art.py rebuilds docs/store/art/feature_1024x500.png from that frame
#   STORE_RES=2778x1284 STORE_SET=apple_6_5            another size / set folder;  STORE_VIEWS=skyway_noon,avenue_noon   fewer views;  QUALITY=2
# Every file is checked: exact size, 24-bit RGB, not a flat or black frame (at least 2000 different colours).
set -uo pipefail
cd "$(dirname "$0")/../.."
RES="${STORE_RES:-1920x1080}"
SET="${STORE_SET:-play_phone}"
VIEWS="${STORE_VIEWS:-skyway_noon,skyway_dusk,avenue_noon,street_dusk}"
OUT="$(realpath -m "${STORE_OUT:-../docs/store/screenshots}")/$SET"
ART="$(realpath -m ../docs/store/art)"
RAW="$OUT/.raw146"
rm -rf "$RAW"; mkdir -p "$RAW"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT="${BOT_TIMEOUT:-2400}" BOT_RES="$RES" QUALITY="${QUALITY:-2}" W144_OUT="$RAW" W144_TAG="store" W144_VIEWS="$VIEWS" \
  flock "${W146_LOCK:-/tmp/w137_godot.lock}" tools/bot.sh res://tests/bot_w145_city_world.gd "$RAW/.seq" 100000 1 2>&1 | grep -E "W144SHOT|SCRIPT ERROR|SHADER ERROR"
python3 -I - "$RAW" "$OUT" "$ART" "$RES" "$VIEWS" <<'PY'
import glob, os, sys
from PIL import Image
raw, out, art, res, views = sys.argv[1:6]
w, h = (int(x) for x in res.split("x"))
bad = 0
for n, view in enumerate(views.split(","), 9):
    hits = glob.glob(os.path.join(raw, "*%s.png" % view))
    name = "%02d_%s.png" % (n, view)
    if not hits:
        print("store_shots_w146: FAIL %s was not captured" % name); bad = 1; continue
    img = Image.open(hits[0]).convert("RGB")
    colours = len(img.resize((320, 180)).getcolors(maxcolors=100000) or [])
    if img.size != (w, h) or colours < 2000:
        print("store_shots_w146: FAIL %s is %dx%d with %d colours (needs %dx%d and a real picture)" % (name, img.size[0], img.size[1], colours, w, h)); bad = 1; continue
    img.save(os.path.join(out, name), optimize=True)
    print("store_shots_w146: ok   %s %dx%d RGB, %d colours in the thumbnail" % (name, w, h, colours))
    if view == "skyway_dusk" and res == "1920x1080":
        img.save(os.path.join(art, "keyframe_1920x1080.png"), optimize=True)
        print("store_shots_w146: ok   art/keyframe_1920x1080.png (the feature graphic's frame)")
sys.exit(bad)
PY
rc=$?
rm -rf "$RAW"
python3 -I tools/release/make_store_art.py || rc=1
exit $rc
