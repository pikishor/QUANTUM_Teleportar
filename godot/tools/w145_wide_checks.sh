#!/usr/bin/env bash
# Wave 145 wide checks (score_w144 "Not done": the sedan DRIVE phase, MED / HIGH probe, flights, touch audit). Each step is one Godot run; wrap the whole script or let it
# take the shared lock per step (W145_LOCK, default /tmp/w137_godot.lock). Rendered steps: Vulkan Mobile on lavapipe under xvfb at 844x390, C_FPS=7, the critic probe by fingers.
#   tools/w145_wide_checks.sh <out_dir> [step ...]     steps: drive fly med high audit mix (default: all); high1 high2 high3 = HIGH in three parts
# Per step: <out>/<step>.log, frames in <out>/<step>/, and one line in <out>/summary.txt:
#   step | exit code | RESULT | SCRIPT ERROR lines | "material is null" lines | "leaked at exit" lines | "still in use at exit" | orphans reported
# The exit code is 0 when every step ended with RESULT PASS and exit code 0 (a crash or an abort at quit is a non-zero exit code).
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:?out dir}")"
shift || true
STEPS=("$@")
[ ${#STEPS[@]} -eq 0 ] && STEPS=(drive fly med high audit mix)
LOCK="${W145_LOCK:-/tmp/w137_godot.lock}"
BIN="$(tools/get_godot.sh)"
mkdir -p "$OUT"
bad=0

probe() {   # name quality phases
  local name="$1" q="$2" phases="$3"
  mkdir -p "$OUT/$name"
  C_Q="$q" C_FPS=7 C_PHASES="$phases" C_SHOTS="$OUT/$name" XDG_DATA_HOME="$OUT/.xdg_$name" \
    flock "$LOCK" timeout "${W145_TIMEOUT:-3300}" xvfb-run -a -s "-screen 0 844x390x24" "$BIN" --rendering-method mobile --resolution 844x390 --path . \
    res://tests/runner.tscn -- --test=res://tests/dev_w136_critic.gd --timeout=3200 > "$OUT/$name.log" 2>&1
  note "$name" $?
}

headless() {   # name test [env...]
  local name="$1" t="$2"
  XDG_DATA_HOME="$OUT/.xdg_$name" flock "$LOCK" timeout 600 "$BIN" --headless --path . res://tests/runner.tscn -- --test="res://tests/$t" >> "$OUT/$name.log" 2>&1
  return $?
}

note() {   # name rc
  local name="$1" rc="$2" log="$OUT/$1.log"
  local res; res="$(grep -c '^RESULT: PASS' "$log" || true)/$(grep -c '^RESULT:' "$log" || true) PASS"
  printf '%s | exit %s | %s | script errors %s | material null %s | leaked at exit %s | still in use %s | %s\n' "$name" "$rc" "$res" \
    "$(grep -c 'SCRIPT ERROR' "$log" || true)" "$(grep -c 'Parameter "material" is null' "$log" || true)" "$(grep -c 'leaked at exit' "$log" || true)" \
    "$(grep -c 'still in use at exit' "$log" || true)" "$(grep -o 'orphans [0-9]*' "$log" | sort -u | tr '\n' ' ')" | tee -a "$OUT/summary.txt"
  if [ "$rc" != 0 ] || ! grep -q '^RESULT: PASS' "$log" || grep -q '^RESULT: FAIL' "$log"; then bad=1; fi
  rm -rf "$OUT/.xdg_$name"
}

for s in "${STEPS[@]}"; do
  case "$s" in
    drive) D_SEC="${D_SEC:-40}" probe drive 0 drive ;;
    fly)   probe fly 0 fly ;;
    med)   probe med 1 walk,map,foes ;;
    high)  probe high 2 walk,map,foes ;;
    high1) C_PART=0:27 probe high1 2 walk,map,foes ;;      # HIGH in three parts: all 79 foes do not fit one 3200 s run on lavapipe (the single run timed out at foe 49)
    high2) C_PART=27:54 probe high2 2 foes ;;
    high3) C_PART=54:999 probe high3 2 foes ;;
    audit) : > "$OUT/audit.log"; rc=0
           for t in test_touch_audit.gd test_touch_audit_menus.gd test_touch_audit_screens.gd test_w137_touch_layout.gd test_w144_goals_touch.gd test_w145_wide.gd; do
             headless audit "$t" || rc=$?
           done
           note audit "$rc" ;;
    mix)   : > "$OUT/mix.log"; W145_AUDIO_DIR="$OUT/mix" headless mix test_w145_audio_mix.gd; note mix $? ;;
    *) echo "unknown step $s" >&2; bad=1 ;;
  esac
done
exit $bad
