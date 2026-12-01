#!/usr/bin/env bash
# w135-vehicles audit: every roster kind at 4 m and 20 m. From godot/:  VIEW_RES=1200x540 tools/vehicle_audit_w135.sh /tmp/prefix kinds=all q=1
set -euo pipefail
cd "$(dirname "$0")/.."
BIN="$(tools/get_godot.sh)"
OUT="$1"; shift
mkdir -p "$(dirname "$OUT")"
timeout ${VIEW_TIMEOUT:-280} xvfb-run -a -s "-screen 0 ${VIEW_RES:-1280x720}x24" "$BIN" --rendering-driver vulkan --rendering-method mobile --resolution ${VIEW_RES:-1280x720} --path . res://tests/vehicle_audit_w135.tscn -- out="$OUT" "$@" 2>&1 | grep -v "^ALSA\|audio driver\|AudioDriver\|dummy driver\|leak\|^WARNING\|^   at\|backtrace\|^ERROR: .*RID" || true
