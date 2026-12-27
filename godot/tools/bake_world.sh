#!/usr/bin/env bash
# Writes assets/world/world_bake.res (WorldBake): roads, rails, waterfalls, airstrips, coast and the world map picture, computed once. Run after changing the ground's code.
set -euo pipefail
cd "$(dirname "$0")/.."
timeout 600 "$(tools/get_godot.sh)" --headless --path . --script res://tools/bake_world.gd 2>&1 | grep -v "ALSA\|audio"
