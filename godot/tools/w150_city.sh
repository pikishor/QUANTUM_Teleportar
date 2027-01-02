#!/usr/bin/env bash
# w150-city look frames: tests/dev_w150_city.gd in the real game at 844x390.   tools/w150_city.sh TAG QUALITY OUTDIR    (env W150_VIEWS, W150_HOURS, W150_WEATHER; W150_OLD=1 = the wave 149 city)
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "$3")"; mkdir -p "$OUT"
export W150_OUT="$OUT" W150_TAG="$1"
flock /tmp/w137_godot.lock timeout "${T:-560}" xvfb-run -a -s "-screen 0 1280x720x24" "$(tools/get_godot.sh)" --rendering-driver vulkan --rendering-method mobile --fixed-fps 30 \
  --resolution 844x390 --path . res://scenes/main.tscn -- --bot=res://tests/dev_w150_city.gd --quality="$2" > "$OUT/$1.log" 2>&1
grep -E "W150SHOT|SCRIPT ERROR|SHADER ERROR|Parse Error" "$OUT/$1.log" | sort | uniq -c | sort -rn | head -60
