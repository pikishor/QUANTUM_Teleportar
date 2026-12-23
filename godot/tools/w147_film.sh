#!/usr/bin/env bash
# w147-models-anim: films of the hero's gaits, the terrace people, the sidewalk crowd and the traffic in the real city (844x390, HUD off, 30 fps).
#   tools/w147_film.sh TAG QUALITY OUTDIR        W144_VIEWS=hero_run,terrace = only these takes;  W147_OLD=1 = the wave 146 hero, people and cars
# Leaves OUTDIR/<tag>.mp4 (all takes, needs ffmpeg) and OUTDIR/<tag>_<view>_strip.jpg (8 frames of the take); the single frames stay in OUTDIR/frames.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"; TAG="$1"
mkdir -p "$OUT/frames"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT=${BOT_TIMEOUT:-1500} BOT_RES=844x390 QUALITY="$2" W144_OUT="$OUT/frames" W144_TAG="$TAG" \
  flock /tmp/w137_godot.lock tools/bot.sh res://tests/bot_w147_film.gd "$OUT/.seq" 100000 1 2>&1 | grep -E "W147FILM|W147PAIR|SCRIPT ERROR|SHADER ERROR"
rm -f "$OUT"/.seq_*.png
python3 - "$OUT" "$TAG" <<'P'
import glob, os, sys
from PIL import Image
out, tag = sys.argv[1:]
for v in ("hero_walk", "hero_run", "hero_sprint", "terrace", "people", "cars"):
    f = sorted(glob.glob(os.path.join(out, "frames", "%s_%s_[0-9]*.png" % (tag, v))))
    if not f:
        continue
    step = 2 if v.startswith("hero_") and v != "hero_walk" else (4 if v == "hero_walk" else len(f) // 8)
    ims = [Image.open(x).convert("RGB") for x in f[::max(1, step)][:8]]
    if v.startswith("hero"):
        ims = [i.crop((222, 0, 622, 390)) for i in ims]
    w, h = ims[0].size
    s = Image.new("RGB", (w * 4, h * 2))
    for k, i in enumerate(ims):
        s.paste(i, (w * (k % 4), h * (k // 4)))
    s.save(os.path.join(out, "%s_%s_strip.jpg" % (tag, v)), quality=88)
P
if command -v ffmpeg >/dev/null; then
  L="$OUT/frames/$TAG.txt"; : > "$L"
  for v in hero_walk hero_run hero_sprint terrace people cars; do for f in "$OUT/frames/${TAG}_${v}_"[0-9]*.png; do [ -e "$f" ] && printf "file '%s'\nduration 0.0333\n" "$f" >> "$L"; done; done
  ffmpeg -loglevel error -y -f concat -safe 0 -i "$L" -r 30 -c:v libx264 -pix_fmt yuv420p -crf 26 "$OUT/$TAG.mp4"
fi
