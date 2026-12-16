#!/usr/bin/env bash
# w143-visuals-world: the city street poses of tests/bot_w143_city_look.gd at phone size (844x390, HUD off), one PNG per view in OUTDIR.
#   tools/w143_city_look.sh TAG QUALITY OUTDIR        e.g. tools/w143_city_look.sh after_low 0 /tmp/look
#   W143V_OLD=1 = the wave 142 look (no building shadows);  W143_VIEWS=street_pm,avenue_pm = only these views
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"
mkdir -p "$OUT"
BOT_TIMEOUT=${BOT_TIMEOUT:-600} BOT_RES=844x390 QUALITY="$2" W143_OUT="$OUT" W143_TAG="$1" \
  flock /tmp/w137_godot.lock tools/bot.sh res://tests/bot_w143_city_look.gd "$OUT/.seq" 100000 1 2>&1 | grep -E "W143SHOT|SCRIPT ERROR|SHADER ERROR"
rm -f "$OUT"/.seq_*.png
