#!/usr/bin/env bash
# w145-city-world: plain city frames and the SKYWAY set-piece at phone size (844x390, HUD off), one PNG per view in OUTDIR.
#   tools/w145_city_world.sh TAG QUALITY OUTDIR        e.g. tools/w145_city_world.sh after_low 0 /tmp/look
#   W145S_OLD=1 W145M_OLD=1 = the wave 144 city;  W144_VIEWS=skyway_noon = only these views. Fixed 30 fps game time (the same moment in every run).
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"
mkdir -p "$OUT"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT=${BOT_TIMEOUT:-600} BOT_RES=844x390 QUALITY="$2" W144_OUT="$OUT" W144_TAG="$1" \
  flock /tmp/w137_godot.lock tools/bot.sh res://tests/bot_w145_city_world.gd "$OUT/.seq" 100000 1 2>&1 | grep -E "W144SHOT|SCRIPT ERROR|SHADER ERROR"
rm -f "$OUT"/.seq_*.png
