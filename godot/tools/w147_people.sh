#!/usr/bin/env bash
# w147: look-dev frames and gait film strips of the street crowd's people (tests/w147_people.gd).  W147_OUT=/tmp/x [W147_VIEWS=face,sit] [W147_OLD=1] tools/w147_people.sh
set -uo pipefail
cd "$(dirname "$0")/.."
export W147_OUT="$(realpath -m "$W147_OUT")"
mkdir -p "$W147_OUT"
flock /tmp/w137_godot.lock timeout 400 xvfb-run -a -s "-screen 0 1280x720x24" "$(tools/get_godot.sh)" --rendering-driver vulkan --rendering-method mobile --resolution "${W147_RES:-1280x500}" --path . \
  res://tests/w147_people.tscn 2>&1 | grep -E "W147SHOT|SCRIPT ERROR|SHADER ERROR|ERROR|Parse|error" | head -40
