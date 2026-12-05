#!/usr/bin/env bash
# Generate the iOS Xcode project from the Godot project. Works on Linux and macOS; building/signing needs macOS + Xcode (tools/ios_build.sh).
#   godot/tools/export_ios.sh            -> build/ios/QuantumTeleportar.xcodeproj
# Optional environment overrides (written into the workspace copy of export_presets.cfg only):
#   IOS_TEAM_ID  IOS_BUNDLE_ID  VERSION_NAME  VERSION_CODE
set -euo pipefail
cd "$(dirname "$0")/.."
BIN="$(tools/get_godot.sh)"
tools/install_templates.sh
P=export_presets.cfg
[ -z "${IOS_TEAM_ID:-}" ]   || sed -i.bak "s|^application/app_store_team_id=.*|application/app_store_team_id=\"$IOS_TEAM_ID\"|" $P
[ -z "${IOS_BUNDLE_ID:-}" ] || sed -i.bak "s|^application/bundle_identifier=.*|application/bundle_identifier=\"$IOS_BUNDLE_ID\"|" $P
if [ -n "${VERSION_NAME:-}" ]; then tools/release/version.sh apply "$VERSION_NAME" "${VERSION_CODE:-}" >/dev/null       # project.godot too: ABOUT shows the store's number
elif [ -n "${VERSION_CODE:-}" ]; then tools/release/version.sh apply "$(tools/release/version.sh name)" "$VERSION_CODE" >/dev/null; fi
rm -f $P.bak
rm -rf build/ios; mkdir -p build/ios
"$BIN" --headless --path . --export-debug iOS build/ios/QuantumTeleportar.ipa 2>&1 | grep -v "^ALSA\|audio driver\|dummy driver" | tail -6 || true
test -d build/ios/QuantumTeleportar.xcodeproj || { echo "error: no Xcode project produced" >&2; exit 1; }
echo "Xcode project: $(pwd)/build/ios/QuantumTeleportar.xcodeproj"
