#!/usr/bin/env bash
# w146-world-hero: plain city frames, the LANTERN ROW set-piece, the cafe terraces with their sitters and the hero's aim stance at phone size (844x390, HUD off), one PNG per view.
#   tools/w146_world_hero.sh TAG QUALITY OUTDIR        e.g. tools/w146_world_hero.sh after_high 2 /tmp/look
#   W146L_OLD=1 W146T_OLD=1 W146G_OLD=1 W146D_OLD=1 = the wave 145 city and hero;  W144_VIEWS=market_dusk = only these views. Fixed 30 fps game time (the same moment in every run).
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"
mkdir -p "$OUT"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT=${BOT_TIMEOUT:-900} BOT_RES=844x390 QUALITY="$2" W144_OUT="$OUT" W144_TAG="$1" \
  flock /tmp/w137_godot.lock tools/bot.sh res://tests/bot_w146_world_hero.gd "$OUT/.seq" 100000 1 2>&1 | grep -E "W144SHOT|W146TERRACE|SCRIPT ERROR|SHADER ERROR"
rm -f "$OUT"/.seq_*.png
