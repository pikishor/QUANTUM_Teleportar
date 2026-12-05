#!/usr/bin/env bash
# The ONE version scheme of the game (w138). The source of truth is `config/version` in project.godot: ABOUT in the game reads it, and the export presets carry the same number.
#   versionName  MAJOR.MINOR.PATCH (what players and the stores show). A CI build that is not a tag adds a suffix: 1.0.0-dev.<run> (debug APK), 1.0.0-rc.<run> (signed test build).
#   versionCode  CODE_BASE + the CI run number. It rises with every CI build, so every Play upload is accepted. The committed presets carry CODE_BASE itself:
#                a build made on a desk is always older than any CI build and is never uploaded to a store.
#   iOS          short_version = MAJOR.MINOR.PATCH (no suffix: Apple takes three integers only), build number = the versionCode.
# Usage:
#   version.sh name [SUFFIX]      prints the version of project.godot, e.g. 1.0.0 or 1.0.0-dev.57
#   version.sh code [RUN]         prints CODE_BASE + RUN (RUN defaults to 0)
#   version.sh apply NAME [CODE]  writes NAME (and CODE) into project.godot and export_presets.cfg of THIS checkout (the export scripts call it; commit the result only for a release bump)
#   version.sh check              exit 1 unless project.godot and all three presets agree
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
G="$ROOT/project.godot"; P="$ROOT/export_presets.cfg"
CODE_BASE=10000
SEMVER='^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$'
name() { sed -n 's|^config/version="\(.*\)"$|\1|p' "$G" | head -1; }
case "${1:-name}" in
  name)
    N="$(name)"; [[ "$N" =~ $SEMVER ]] || { echo "error: config/version '$N' in project.godot is not MAJOR.MINOR.PATCH" >&2; exit 1; }
    if [ -n "${2:-}" ]; then echo "${N%%-*}-$2"; else echo "$N"; fi ;;
  code)
    RUN="${2:-0}"; [[ "$RUN" =~ ^[0-9]+$ ]] || { echo "error: run number '$RUN' is not a number" >&2; exit 1; }
    echo $((CODE_BASE + RUN)) ;;
  apply)
    N="${2:-}"; C="${3:-}"
    [[ "$N" =~ $SEMVER ]] || { echo "error: version name '$N' is not MAJOR.MINOR.PATCH[-suffix]" >&2; exit 1; }
    if [ -n "$C" ]; then
      { [[ "$C" =~ ^[0-9]+$ ]] && [ "$C" -ge 1 ] && [ "$C" -le 2100000000 ]; } || { echo "error: version code '$C' is not a whole number Play accepts" >&2; exit 1; }
    fi
    sed -i.bak "s|^config/version=.*|config/version=\"$N\"|" "$G"
    sed -i.bak "s|^version/name=.*|version/name=\"$N\"|; s|^application/short_version=.*|application/short_version=\"${N%%-*}\"|" "$P"
    if [ -n "$C" ]; then
      sed -i.bak "s|^version/code=.*|version/code=$C|; s|^application/version=.*|application/version=\"$C\"|" "$P"
    fi
    rm -f "$G.bak" "$P.bak"
    echo "version $N${C:+ (code $C)}" ;;
  check)
    N="$(name)"; bad=0
    [[ "$N" =~ $SEMVER ]] || { echo "config/version '$N' is not MAJOR.MINOR.PATCH"; bad=1; }
    while IFS= read -r v; do [ "$v" = "$N" ] || { echo "export_presets.cfg version/name '$v' is not '$N'"; bad=1; }; done < <(sed -n 's|^version/name="\(.*\)"$|\1|p' "$P")
    IV="$(sed -n 's|^application/short_version="\(.*\)"$|\1|p' "$P")"
    [ "$IV" = "${N%%-*}" ] || { echo "iOS short_version '$IV' is not '${N%%-*}'"; bad=1; }
    CODES="$( { sed -n 's|^version/code=\(.*\)$|\1|p' "$P"; sed -n 's|^application/version="\(.*\)"$|\1|p' "$P"; } | sort -u)"
    [ "$(echo "$CODES" | wc -l)" = 1 ] || { echo "the presets carry different version codes: $(echo $CODES)"; bad=1; }
    [ "$bad" = 0 ] && echo "version $N, code $CODES"
    exit "$bad" ;;
  *) echo "usage: version.sh name [SUFFIX] | code [RUN] | apply NAME [CODE] | check" >&2; exit 2 ;;
esac
