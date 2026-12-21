#!/usr/bin/env bash
# Wave 146 LOW-END PERF GATE (score_w145 Store 6: "low-end device testing ... not seen"; gap 2: "a low-end perf gate"). One command, exit 1 when the weakest phones the
# game is sold to would be over budget. It only READS existing budgets (scripts/common/perf_probe.gd BUDGETS / LOW_PLUS_BUDGET / TEX_MB_MAX); it raises none.
#   tools/w146_lowend_gate.sh <out_dir> [step ...]      steps: lowplus low compat cpu (default: all)
#   lowplus  the staged full-game view on LOW+ (the tier AUTO gives a weak phone), phone resolution 844x390, touch layout: draws, triangles, death burst, texture memory
#   low      the same on LOW
#   compat   LOW+ on the OpenGL Compatibility renderer (phones without Vulkan): its own, lower pool caps and budget
#   cpu      the CPU frame of a 12-enemy fight on LOW+ (headless: script + physics, no renderer), 240 frames, against a CEILING on this reference machine (a 2.3 GHz Xeon
#            vCPU): average 13.0 ms and p95 21.0 ms at most (measured in wave 146: 10.3 to 11.9 ms average, 16.8 to 17.9 ms p95 in three runs), nodes under 7000. It is a
#            no-regression gate: the CPU frame may not grow. It also PRINTS what that frame would be on a core 2x and 4x slower; that line is an estimate, not a verdict:
#            how a real low-end phone runs can only be measured on one (docs/store/README.md, "Open").
# Each step is one or two Godot runs under the shared lock (W146_LOCK, default /tmp/w137_godot.lock). Output: <out>/<step>.log and one line per step in <out>/lowend_gate.txt.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:?out dir}")"
shift || true
STEPS=("$@")
[ ${#STEPS[@]} -eq 0 ] && STEPS=(lowplus low compat cpu)
LOCK="${W146_LOCK:-/tmp/w137_godot.lock}"
mkdir -p "$OUT"
bad=0
say() { echo "$*" | tee -a "$OUT/lowend_gate.txt"; }

perf() {   # name tier [env...]
  local name="$1" tier="$2"
  PERF_CHECK=1 PERF_AIR=0 BOT_TOUCH=1 PERF_RES=844x390 flock "$LOCK" tools/perf_report.sh "$tier" > "$OUT/$name.log" 2>&1
  local rc=$?
  local res; res="$(grep '^PERF RESULT' "$OUT/$name.log" | tail -1)"
  local errs; errs="$(grep -c 'SCRIPT ERROR' "$OUT/$name.log" || true)"
  if [ "$rc" != 0 ] || [ -z "$res" ] || echo "$res" | grep -q 'verdict=OVER\|NO_RESULT' || [ "$errs" != 0 ]; then bad=1; say "LOWEND $name FAIL (exit $rc, script errors $errs): ${res:-no result}"; else say "LOWEND $name PASS: $res"; fi
}

for s in "${STEPS[@]}"; do
  case "$s" in
    lowplus) perf lowplus lp ;;
    low)     perf low 0 ;;
    compat)  RENDERER=compat perf compat lp ;;
    cpu)     CPU_LOWPLUS=1 CPU_ENEMIES=12 flock "$LOCK" tools/cpu_frame.sh 0 > "$OUT/cpu.log" 2>&1
             line="$(grep '^CPU RESULT' "$OUT/cpu.log" | tail -1)"
             if [ -z "$line" ]; then bad=1; say "LOWEND cpu FAIL: no result"; continue; fi
             verdict="$(echo "$line" | awk -v ca="${LOWEND_CPU_AVG_MS:-13.0}" -v cp="${LOWEND_CPU_P95_MS:-21.0}" '{ for (i = 1; i <= NF; i++) { split($i, kv, "="); v[kv[1]] = kv[2] } ;
               ok = (v["avg_ms"] <= ca && v["p95_ms"] <= cp && v["nodes"] < 7000);
               printf "%s: avg %.2f ms (ceiling %.1f), p95 %.2f ms (ceiling %.1f), nodes %d (limit 7000). Estimate only: a core 2x slower %.0f / %.0f ms, 4x slower %.0f / %.0f ms (avg / p95; a 30 fps frame is 33.3 ms)", (ok ? "PASS" : "FAIL"), v["avg_ms"], ca, v["p95_ms"], cp, v["nodes"], v["avg_ms"] * 2, v["p95_ms"] * 2, v["avg_ms"] * 4, v["p95_ms"] * 4 }')"
             case "$verdict" in PASS*) ;; *) bad=1 ;; esac
             say "LOWEND cpu $verdict" ;;
    *) echo "unknown step $s" >&2; bad=1 ;;
  esac
done
say "LOWEND GATE $([ $bad = 0 ] && echo PASS || echo FAIL) (steps: ${STEPS[*]})"
exit $bad
