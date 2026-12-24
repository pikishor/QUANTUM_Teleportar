#!/usr/bin/env bash
# w148-look: films of the hero's weight and the car's feel in the real city (844x390, HUD off, 30 fps); see tests/bot_w148_film.gd.
#   tools/w148_film.sh TAG QUALITY OUTDIR      W144_VIEWS=corner,stop = only these takes;  W148_OLD=1 = wave 147;  W148_HOUR=21 = the hour
# Leaves OUTDIR/<tag>_<view>.jpg: 8 frames of a take in two rows, or the one still.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"; TAG="$1"
mkdir -p "$OUT/frames"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT=${BOT_TIMEOUT:-1500} BOT_RES=844x390 QUALITY="$2" W144_OUT="$OUT/frames" W144_TAG="$TAG" \
  flock /tmp/w137_godot.lock tools/bot.sh res://tests/bot_w148_film.gd "$OUT/.seq" 100000 1 2>&1 | grep -E "W148FILM|SCRIPT ERROR|SHADER ERROR|Parse Error|at: "
rm -f "$OUT"/.seq_*.png
python3 - "$OUT" "$TAG" <<'P'
import glob, os, sys
from PIL import Image
out, tag = sys.argv[1:]
for v in ("front", "back", "side", "stop", "turn", "land", "hit", "corner", "brake", "crash", "traffic"):
    f = sorted(glob.glob(os.path.join(out, "frames", "%s_%s_[0-9]*.png" % (tag, v))))
    if not f:
        continue
    if len(f) == 1:
        Image.open(f[0]).convert("RGB").save(os.path.join(out, "%s_%s.jpg" % (tag, v)), quality=92)
        continue
    step = max(1, len(f) // 8)
    ims = [Image.open(x).convert("RGB") for x in f[::step][:8]]
    if v in ("stop", "turn", "land", "hit"):
        ims = [i.crop((222, 0, 622, 390)) for i in ims]
    w, h = ims[0].size
    s = Image.new("RGB", (w * 4, h * 2))
    for k, i in enumerate(ims):
        s.paste(i, (w * (k % 4), h * (k // 4)))
    s.save(os.path.join(out, "%s_%s.jpg" % (tag, v)), quality=88)
P
