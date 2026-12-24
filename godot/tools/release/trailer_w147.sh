#!/usr/bin/env bash
# Wave 147: a short store trailer from MOVING frames of the real game (tests/bot_w147_trailer.gd: seven views of the current city and hero, each about 2 s, HUD off,
# fixed 30 fps game time; it opens on the first picture, not on black, w148), encoded with ffmpeg (H.264, yuv420p, no audio track: the game's music is not mixed in here).
#   godot/tools/release/trailer_w147.sh                 docs/store/trailer/trailer_1280x720.mp4 + trailer_poster.jpg + trailer.txt (what it is, frame count, seconds)
#   TRAILER_RES=1920x886 (App Store preview, landscape 6.5 inch)  QUALITY=1|2  TRAILER_OUT=<dir>
# Software Vulkan renders about a frame a second at this size: the run takes several minutes. Exit 1 when no frames came or a frame is flat.
set -uo pipefail
cd "$(dirname "$0")/../.."
RES="${TRAILER_RES:-1280x720}"
OUT="$(realpath -m "${TRAILER_OUT:-../docs/store/trailer}")"
RAW="$OUT/.raw"
rm -rf "$RAW"; mkdir -p "$RAW"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT="${BOT_TIMEOUT:-2400}" BOT_RES="$RES" QUALITY="${QUALITY:-1}" W144_OUT="$RAW" W144_TAG="trailer" \
  flock "${W146_LOCK:-/tmp/w137_godot.lock}" tools/bot.sh res://tests/bot_w147_trailer.gd "$RAW/.seq" 100000 1 2>&1 | grep -E "W144SHOT|SCRIPT ERROR|SHADER ERROR"
n=$(ls "$RAW"/tr_*.jpg 2>/dev/null | wc -l)
if [ "$n" -lt 60 ]; then echo "trailer_w147: FAIL only $n frames"; rm -rf "$RAW"; exit 1; fi
name="trailer_${RES}.mp4"
ffmpeg -hide_banner -loglevel error -y -framerate 30 -i "$RAW/tr_%05d.jpg" -vf "fade=t=out:st=$(awk -v n="$n" 'BEGIN { printf "%.2f", n / 30.0 - 0.6 }'):d=0.6,format=yuv420p" \
  -c:v libx264 -preset slow -crf "${TRAILER_CRF:-23}" -movflags +faststart -an "$OUT/$name" || { echo "trailer_w147: FAIL ffmpeg"; rm -rf "$RAW"; exit 1; }
cp "$RAW/tr_$(printf '%05d' $(( n / 12 ))).jpg" "$OUT/trailer_poster.jpg"
python3 -I - "$RAW" "$n" <<'PY' || { echo "trailer_w147: FAIL a flat frame"; rm -rf "$RAW"; exit 1; }
import glob, os, sys
from PIL import Image
files = sorted(glob.glob(os.path.join(sys.argv[1], "tr_*.jpg")))
bad = 0
for f in files[::15]:
    img = Image.open(f).convert("RGB").resize((320, 180))
    if len(img.getcolors(maxcolors=100000) or []) < 1500:
        print("flat frame", os.path.basename(f)); bad = 1
sys.exit(bad)
PY
{
  echo "QUANTUM Teleportar store trailer (wave 147)"
  echo "file: $name, $RES, 30 fps, $n frames, $(awk -v n="$n" 'BEGIN { printf "%.1f", n / 30.0 }') s, H.264 yuv420p, no audio"
  echo "source: moving frames of the real game, tests/bot_w147_trailer.gd, tier $( [ "${QUALITY:-1}" = 2 ] && echo HIGH || { [ "${QUALITY:-1}" = 1 ] && echo MED || echo LOW; } ), software Vulkan (lavapipe), HUD off"
  echo "made by: godot/tools/release/trailer_w147.sh"
} > "$OUT/trailer.txt"
cat "$OUT/trailer.txt"
rm -rf "$RAW"
