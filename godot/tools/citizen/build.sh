#!/usr/bin/env bash
# w147: rebuild the street crowd's people (meshes and bone animation) from the CC0 kits of Quaternius.
#   BLENDER_PY="$(tools/setup_python.sh)" tools/citizen/build.sh        (fetches the two Universal Animation Library zips from OpenGameArt when absent, like tools/hero/clips.sh)
set -euo pipefail
cd "$(dirname "$0")/../.."
W="${CLIPS_WORK:-/tmp/hero_clips_work}"
mkdir -p "$W"
UA="QuantumTeleportar-assetfetch/1.0 (CC0 asset research)"
if [ ! -d "$W/u1" ] || [ ! -d "$W/u2" ]; then
  [ -f "$W/ual1.zip" ] || curl -sS -A "$UA" -o "$W/ual1.zip" https://opengameart.org/sites/default/files/universal_animation_librarystandard.zip
  [ -f "$W/ual2.zip" ] || curl -sS -A "$UA" -o "$W/ual2.zip" https://opengameart.org/sites/default/files/universal_animation_library_2standard.zip
  mkdir -p "$W/u1" "$W/u2"
  unzip -q -o "$W/ual1.zip" -d "$W/u1"
  unzip -q -o "$W/ual2.zip" -d "$W/u2"
fi
"${BLENDER_PY:-.venv-tools/bin/python}" tools/citizen/build_citizen_w147.py "$(cd .. && pwd)" "$W/u1/Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb" \
  "$W/u2/Universal Animation Library 2 [Standard]/Unreal-Godot/UAL2_Standard.glb" "$W/citizen_w147.json"
"$(tools/get_godot.sh)" --headless --path . --script tools/citizen/bake_citizen_w147.gd -- "$W/citizen_w147.json" 2>&1 | grep -v "^ALSA\|audio driver\|AudioDriver\|dummy driver"
