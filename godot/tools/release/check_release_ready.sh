#!/usr/bin/env bash
# Release-readiness checklist. Read-only: validates export presets, version, icon, and (optionally) the size of built packages.
#   godot/tools/release/check_release_ready.sh                      checks the repo files
#   godot/tools/release/check_release_ready.sh --built DIR          also reports/validates *.apk and *.aab in DIR
#   SOFT_LIMIT_MB=1024 (APK soft target, default 1024)  STRICT=1 (warnings fail too)
# Exit 1 on any FAIL; warnings (WARN) exit 0 unless STRICT=1. Never prints secrets.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILT=""
if [ "${1:-}" = "--built" ]; then BUILT="${2:-}"; fi
P="$ROOT/export_presets.cfg"; G="$ROOT/project.godot"
LIMIT="${SOFT_LIMIT_MB:-1024}"
fails=0; warns=0
ok()   { printf '  [ OK ] %s\n' "$*"; }
warn() { printf '  [WARN] %s\n' "$*"; warns=$((warns+1)); }
fail() { printf '  [FAIL] %s\n' "$*"; fails=$((fails+1)); }
opt()  { # opt <preset-name> <key>: value of a key inside that preset's options section
  python3 -I - "$P" "$1" "$2" <<'PY'
import re,sys
path,name,key=sys.argv[1:4]
cur=None; opts={}; names={}
for line in open(path,encoding="utf-8"):
    line=line.rstrip("\n")
    m=re.match(r'\[(preset\.\d+)(\.options)?\]',line)
    if m: cur=(m.group(1),bool(m.group(2))); continue
    if cur and '=' in line:
        k,v=line.split('=',1)
        if not cur[1] and k=='name': names[v.strip('"')]=cur[0]
        if cur[1]: opts[(cur[0],k)]=v.strip('"')
pid=names.get(name)
print(opts.get((pid,key),"") if pid else "")
PY
}
echo "Quantum Teleportar release readiness"
echo
echo "Presets"
[ -f "$P" ] || { fail "export_presets.cfg missing"; exit 1; }
for n in "Android" "Android AAB" "iOS"; do
  [ -n "$(grep -F "name=\"$n\"" "$P")" ] && ok "preset '$n' present" || fail "preset '$n' missing"
done
AID="$(opt Android package/unique_name)"; BID="$(opt iOS application/bundle_identifier)"
[ "$AID" = "$(opt 'Android AAB' package/unique_name)" ] && ok "APK and AAB share package id $AID" || fail "APK and AAB package ids differ"
[ "$AID" = "$BID" ] && ok "Android and iOS ids match ($AID)" || warn "Android id '$AID' and iOS id '$BID' differ (allowed, but check it is intended)"
[[ "$AID" =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$ ]] && ok "package id format valid" || fail "package id '$AID' is not a valid Android id"
case "$AID" in com.example*|*godotengine*) fail "package id is a placeholder";; esac
echo
echo "Android architectures and permissions"
for pr in "Android" "Android AAB"; do
  [ "$(opt "$pr" architectures/arm64-v8a)" = "true" ] || fail "$pr: arm64-v8a must be on"
  for a in armeabi-v7a x86 x86_64; do [ "$(opt "$pr" "architectures/$a")" = "false" ] || fail "$pr: architectures/$a must be off (64-bit arm only)"; done
  [ "$(opt "$pr" permissions/internet)" = "false" ] || warn "$pr: INTERNET permission is on (the game collects no data and needs none; disclose it if you keep it)"
  for perm in camera record_audio read_external_storage write_external_storage; do
    [ "$(opt "$pr" "permissions/$perm")" != "true" ] || fail "$pr: unneeded permission $perm is on"
  done
  # w137: VIBRATE is NEEDED (OPTIONS > VIBRATION / HAPTICS call Input.vibrate_handheld, which does nothing without it). It is a normal permission: no prompt, no personal data.
  [ "$(opt "$pr" permissions/vibrate)" = "true" ] || fail "$pr: permissions/vibrate must be on (the VIBRATION and HAPTICS options do nothing on a phone without it)"
done
ok "checked arm64-only and permission flags on both Android presets"
[ "$(opt 'Android AAB' gradle_build/use_gradle_build)" = "true" ] && ok "AAB uses the Gradle build (required for .aab)" || fail "AAB preset must set gradle_build/use_gradle_build=true"
[ "$(opt 'Android AAB' gradle_build/export_format)" = "1" ] && ok "AAB export_format=1" || fail "AAB preset export_format must be 1"
echo
echo "Version"
VN="$(opt Android version/name)"; VC="$(opt Android version/code)"
[[ "$VN" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z.]+)?$ ]] && ok "version/name $VN" || fail "version/name '$VN' is not semver"
# w138: one version scheme (tools/release/version.sh). project.godot is the source (ABOUT shows it), the presets follow, a store build is 1.0.0 or later.
PV="$(sed -n 's|^config/version="\(.*\)"$|\1|p' "$G" | head -1)"
[ -n "$PV" ] && ok "project.godot config/version $PV (shown in ABOUT)" || fail "project.godot has no config/version: ABOUT shows 'VERSION' with no number"
[ "$PV" = "$VN" ] && ok "project.godot and the Android presets carry the same version" || fail "project.godot config/version '$PV' differs from the preset version/name '$VN' (run tools/release/version.sh apply)"
[ "${VN%%.*}" -ge 1 ] 2>/dev/null && ok "version is a release version (1.0.0 or later)" || fail "version/name '$VN' is a pre-release number: a store build starts at 1.0.0"
[[ "$VC" =~ ^[0-9]+$ ]] && [ "$VC" -ge 10000 ] && ok "version/code $VC (CI builds use 10000 + the run number, so it rises with every Play upload)" || fail "version/code '$VC' invalid (the scheme starts at 10000, see tools/release/version.sh)"
[ "$(opt iOS application/version)" = "$VC" ] && ok "iOS build number matches the version code" || fail "iOS application/version '$(opt iOS application/version)' differs from version/code '$VC'"
[ "$VN" = "$(opt 'Android AAB' version/name)" ] && [ "$VC" = "$(opt 'Android AAB' version/code)" ] && ok "APK and AAB versions agree" || fail "APK and AAB versions differ"
IV="$(opt iOS application/short_version)"
[ "$IV" = "${VN%%-*}" ] && ok "iOS short version $IV matches" || fail "iOS short_version '$IV' differs from Android '$VN'"
echo
echo "iOS"
[ "$(opt iOS architectures/arm64)" = "true" ] && ok "arm64" || fail "iOS arm64 must be on"
MIN="$(opt iOS application/min_ios_version)"; ok "min iOS $MIN"
TEAM="$(opt iOS application/app_store_team_id)"
[ "$TEAM" = "ABCDE12345" ] && warn "iOS team id is the placeholder (CI overrides it from the IOS_TEAM_ID secret)" || ok "iOS team id set"
echo
echo "Display and textures"
ORI="$(grep -E '^window/handheld/orientation=' "$G" | cut -d= -f2)"
[ -n "$ORI" ] && ok "orientation=$ORI (4 = sensor landscape)" || warn "no orientation set in project.godot"
grep -q '^textures/vram_compression/import_etc2_astc=true' "$G" && ok "ETC2/ASTC texture import on" || fail "textures/vram_compression/import_etc2_astc must be true"
echo
echo "Icon"
ICON="$(grep -E '^config/icon=' "$G" | sed 's/.*"res:\/\/\(.*\)"/\1/')"
if [ -n "$ICON" ] && [ -f "$ROOT/$ICON" ]; then ok "project icon $ICON"; else fail "project icon '$ICON' not found"; fi
case "$ICON" in *.svg) warn "icon is an SVG; Godot rasterises it for Android/iOS, but a hand-made 1024x1024 PNG (no transparency for iOS) is recommended for the stores";; esac
echo
for pr in "Android" "Android AAB"; do
  for layer in main_192x192 adaptive_foreground_432x432 adaptive_background_432x432 adaptive_monochrome_432x432; do
    L="$(opt "$pr" "launcher_icons/$layer")"; L="${L#res://}"
    { [ -n "$L" ] && [ -f "$ROOT/$L" ]; } || fail "$pr: launcher icon layer $layer '$L' not found"
  done
done
ok "launcher icon and adaptive layers (foreground, background, monochrome) present on both Android presets"
SPL="$(sed -n 's|^boot_splash/image="res://\(.*\)"$|\1|p' "$G" | head -1)"
if [ -n "$SPL" ] && [ -f "$ROOT/$SPL" ]; then ok "boot splash $SPL (the game's own, not the engine logo)"; else fail "no boot splash image set in project.godot: the build opens on the engine's logo"; fi
grep -q '^boot_splash/bg_color=' "$G" && ok "boot splash background colour set" || fail "boot_splash/bg_color not set (the engine's grey shows round the splash)"
echo
echo "Backup"
for pr in "Android" "Android AAB"; do
  [ "$(opt "$pr" user_data_backup/allow)" = "false" ] || fail "$pr: user_data_backup/allow must be false (the privacy policy says Android saves are left out of cloud backup)"
done
ok "Android cloud backup off on both presets"
echo
echo "Secrets (names only; values are never read here)"
for s in ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD; do
  if [ -n "${!s:-}" ]; then ok "$s present in this shell"; else printf '  [ -- ] %s not set in this shell (set it as a GitHub secret; see docs/RELEASE.md)\n' "$s"; fi
done
echo
echo "Package size (soft target: APK < ${LIMIT} MB)"
if [ -n "$BUILT" ]; then
  found=0
  for f in "$BUILT"/*.apk "$BUILT"/*.aab; do
    [ -f "$f" ] || continue; found=1
    mb=$(( ($(stat -c %s "$f" 2>/dev/null || stat -f %z "$f") + 1048575) / 1048576 ))
    case "$f" in
      *.apk) [ "$mb" -lt "$LIMIT" ] && ok "$(basename "$f"): ${mb} MB" || warn "$(basename "$f"): ${mb} MB is over the ${LIMIT} MB soft target";;
      *) # w140: the bundle may be any size; what Play limits is the base module (200 MB) and each asset pack (1.5 GB). tools/release/asset_packs.py reads them.
         if AP="$(python3 -I "$ROOT/tools/release/asset_packs.py" check "$f" 2>&1)"; then ok "$(basename "$f"): ${mb} MB; $(printf '%s' "$AP" | tail -1 | sed 's/^ *OK: //')"
         else fail "$(basename "$f"): $(printf '%s' "$AP" | tail -1)"; fi;;
    esac
  done
  [ "$found" = 1 ] || warn "no .apk/.aab in $BUILT"
else
  echo "  (no --built DIR given; reporting source asset size instead)"
  if [ -d "$ROOT/assets" ]; then
    mb=$(( $(du -sk "$ROOT/assets" | awk '{print $1}') / 1024 ))
    [ "$mb" -lt "$LIMIT" ] && ok "assets folder: ${mb} MB (pack is usually smaller after VRAM compression)" || warn "assets folder ${mb} MB exceeds ${LIMIT} MB"
  fi
fi
echo
echo "Play Asset Delivery (base module 200 MB, each asset pack 1.5 GB)"
if AP="$(python3 -I "$ROOT/tools/release/asset_packs.py" plan 2>&1)"; then printf '%s\n' "$AP" | sed 's/^/  /'; ok "the asset pack plan is inside Play's limits"
elif printf '%s' "$AP" | grep -q 'not imported'; then echo "  (project not imported here: run tools/import.sh to see the pack sizes)"
else fail "$(printf '%s' "$AP" | tail -1)"; fi
echo
echo "Store documents"
REPO="$(cd "$ROOT/.." && pwd)"
[ -f "$REPO/docs/RELEASE.md" ] && ok "docs/RELEASE.md" || fail "docs/RELEASE.md missing"
PP="$REPO/docs/PRIVACY_POLICY.md"
if [ -f "$PP" ]; then
  ok "docs/PRIVACY_POLICY.md"
  grep -qi 'draft' "$PP" && fail "the privacy policy still says DRAFT" || ok "the privacy policy is not a draft"
  N="$(sed '/^## Notes for the owner/,$d' "$PP" | grep -c '\[[A-Z][A-Z ]*\]')"
  [ "$N" = 0 ] && ok "publisher details filled in" || warn "the privacy policy has $N line(s) with a [FIELD] only the owner can fill in (publisher, contact, date)"
else fail "docs/PRIVACY_POLICY.md missing"; fi
grep -q '^const PRIVACY_URL := ""' "$ROOT/scripts/ui/about_screen.gd" && warn "AboutScreen.PRIVACY_URL is empty: host the policy and paste the URL (the stores need one too)" || ok "privacy policy URL set in the game"
# w140: the hosted page (GitHub Pages, /docs) is built from the policy file; the game's PRIVACY POLICY button opens it.
if [ -f "$REPO/docs/privacy/index.html" ]; then
  python3 -I "$ROOT/tools/release/make_privacy_page.py" --check >/dev/null 2>&1 && ok "docs/privacy/index.html (the hosted page) matches the policy file" || fail "docs/privacy/index.html differs from docs/PRIVACY_POLICY.md: run tools/release/make_privacy_page.py"
else fail "docs/privacy/index.html missing: run tools/release/make_privacy_page.py"; fi
[ -x "$ROOT/tools/release/store_shots.sh" ] && ok "store screenshot script: tools/release/store_shots.sh ($("$ROOT/tools/release/store_shots.sh" --list | wc -l) sizes)" || fail "tools/release/store_shots.sh missing"
N="$(ls "$REPO/docs/store/screenshots/play_phone"/*.png 2>/dev/null | wc -l)"
[ "$N" -ge 2 ] && ok "docs/store/screenshots/play_phone: $N screenshots (Play wants 2 to 8)" || warn "no Play phone screenshots yet: run tools/release/store_shots.sh play_phone"
for f in README.md LISTING.md DATA_SAFETY.md CONTENT_RATING.md art/icon_512.png art/feature_1024x500.png; do
  [ -f "$REPO/docs/store/$f" ] && ok "docs/store/$f" || fail "docs/store/$f missing"
done
echo
echo "Summary: $fails failure(s), $warns warning(s)"
[ "$fails" -eq 0 ] && { [ "${STRICT:-0}" = 1 ] && [ "$warns" -gt 0 ] && exit 1; exit 0; }
exit 1
