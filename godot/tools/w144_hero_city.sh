#!/usr/bin/env bash
# w144-hero-city: plain walk frames of the hero (run, aim + fire, hit, vault) and the city streets at phone size (844x390, HUD off), one PNG per view in OUTDIR.
#   tools/w144_hero_city.sh TAG QUALITY OUTDIR        e.g. tools/w144_hero_city.sh after_low 0 /tmp/look
#   W144_OLD=1 = the wave 143 hero and city;  W144_VIEWS=run_a,hit = only these views. Fixed 30 fps game time (the same moment in every run).
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"
mkdir -p "$OUT"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT=${BOT_TIMEOUT:-600} BOT_RES=844x390 QUALITY="$2" W144_OUT="$OUT" W144_TAG="$1" \
  flock /tmp/w137_godot.lock tools/bot.sh res://tests/bot_w144_hero_city.gd "$OUT/.seq" 100000 1 2>&1 | grep -E "W144SHOT|SCRIPT ERROR|SHADER ERROR"
rm -f "$OUT"/.seq_*.png
