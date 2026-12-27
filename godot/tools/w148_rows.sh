#!/usr/bin/env bash
# w148-world: the four DISTRICT ROWS (SPICE BAZAAR, FORGE ROW, WASH LANE, HALO WALK) at phone size (844x390, HUD off), one PNG per view (tests/bot_w148_rows.gd).
#   tools/w148_rows.sh TAG QUALITY OUTDIR        W144_VIEWS=d1_avenue,d1_room = only these;  W148W_OLD=1 = the older city from the same spots
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"
mkdir -p "$OUT"
ENGINE_ARGS="--fixed-fps 30" BOT_TIMEOUT=${BOT_TIMEOUT:-900} BOT_RES=844x390 QUALITY="$2" W144_OUT="$OUT" W144_TAG="$1" \
  flock /tmp/w137_godot.lock tools/bot.sh res://tests/bot_w148_rows.gd "$OUT/.seq" 100000 1 2>&1 | grep -E "W144SHOT|SCRIPT ERROR|SHADER ERROR|Parse Error|^ *at:"
rm -f "$OUT"/.seq_*.png
