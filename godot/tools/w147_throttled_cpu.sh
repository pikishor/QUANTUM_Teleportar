#!/usr/bin/env bash
# Wave 147: the CPU frame of a fight under a THROTTLED CPU. A SIMULATION of a slow phone core, not a phone: the same x86 code on this machine, held to one core
# (taskset) and to 1/N of that core's time by a cgroup CFS quota (cpu.cfs_quota_us / cpu.cfs_period_us, a 4 ms period so a frame is slowed evenly and not frozen for
# long gaps). What it shows honestly: the frame time when the script and physics side has N times less CPU. What it does not show: an ARM core's cache and branch
# behaviour, thermal limits, the GPU and the draw submission (the probe is headless: tests/cpu_probe.gd).
#   tools/w147_throttled_cpu.sh <out_dir> [factor ...]      factors default "1 2 4" (1 = one core, no quota)
#   env W147_CPU_TIER (default 0), W147_CPU_LOWPLUS (default 1 = LOW+; empty = plain LOW), CPU_ENEMIES (default 12), CPU_FRAMES (default 240)
# Output: <out>/throttle_x<N>.log (the probe's CPU lines and the PerfTimers table), <out>/throttled_cpu.txt (one line per factor with the measured slowdown of a
# fixed busy loop inside the same cgroup, so the factor is a measurement and not a setting).
# Needs root and a cgroup v1 cpu controller (or v2 cpu.max); without them it says so and exits 2: it never prints a made-up number.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:?out dir}")"; shift
FACTORS=("$@"); [ ${#FACTORS[@]} -eq 0 ] && FACTORS=(1 2 4)
BIN="$(tools/get_godot.sh)"
LOCK="${W147_LOCK:-/tmp/w137_godot.lock}"
CORE="${W147_CORE:-$(( $(nproc) - 1 ))}"
PERIOD=4000
mkdir -p "$OUT"
: > "$OUT/throttled_cpu.txt"
say() { echo "$*" | tee -a "$OUT/throttled_cpu.txt"; }
V1=/sys/fs/cgroup/cpu; V2=/sys/fs/cgroup
BURN='import time
t=time.perf_counter(); x=0
for i in range(4000000): x+=i*i
print("%.4f" % (time.perf_counter()-t))'
say "THROTTLED CPU (a simulation on $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs), core $CORE; not a phone)"
bad=0
for f in "${FACTORS[@]}"; do
  cg=""
  if [ "$f" != 1 ]; then
    quota=$(( PERIOD / f )); [ "$quota" -lt 1000 ] && quota=1000
    if [ -d "$V1" ] && mkdir -p "$V1/w147_x$f" 2>/dev/null && echo "$PERIOD" > "$V1/w147_x$f/cpu.cfs_period_us" 2>/dev/null && echo "$quota" > "$V1/w147_x$f/cpu.cfs_quota_us" 2>/dev/null; then
      cg="$V1/w147_x$f/cgroup.procs"
    elif [ -f "$V2/cgroup.controllers" ] && mkdir -p "$V2/w147_x$f" 2>/dev/null && echo "$quota $PERIOD" > "$V2/w147_x$f/cpu.max" 2>/dev/null; then
      cg="$V2/w147_x$f/cgroup.procs"
    else
      say "THROTTLE x$f SKIPPED: no writable cgroup cpu controller here (needs root)"; bad=2; continue
    fi
  fi
  # the subshell joins the cgroup, then everything it starts is inside it
  (
    [ -n "$cg" ] && echo "$BASHPID" > "$cg"
    free=$(taskset -c "$CORE" python3 -c "$BURN")
    echo "burn_s=$free" > "$OUT/throttle_x$f.burn"
    LP="${W147_CPU_LOWPLUS-1}"
    env CPU_TIER="${W147_CPU_TIER:-0}" CPU_ENEMIES="${CPU_ENEMIES:-12}" CPU_FRAMES="${CPU_FRAMES:-240}" ${LP:+CPU_LOWPLUS=1} \
      flock "$LOCK" timeout "${W147_CPU_TIMEOUT:-900}" taskset -c "$CORE" "$BIN" --headless --fixed-fps 30 --path . res://tests/runner.tscn -- \
      --test=res://tests/cpu_probe.gd --timeout=880 --quality="${W147_CPU_TIER:-0}" ${LP:+--low-plus} > "$OUT/throttle_x$f.raw" 2>&1
  )
  grep -E "^CPU|^  [A-Za-z]|SCRIPT ERROR" "$OUT/throttle_x$f.raw" > "$OUT/throttle_x$f.log"
  rm -f "$OUT/throttle_x$f.raw"
  burn=$(cut -d= -f2 "$OUT/throttle_x$f.burn"); rm -f "$OUT/throttle_x$f.burn"
  [ "$f" = 1 ] && base="$burn"
  line="$(grep '^CPU RESULT' "$OUT/throttle_x$f.log" | tail -1)"
  if [ -z "$line" ]; then say "THROTTLE x$f FAIL: no result"; bad=1; continue; fi
  slow=$(awk -v a="$burn" -v b="${base:-$burn}" 'BEGIN { printf "%.2f", a / b }')
  say "THROTTLE x$f (busy loop measured x$slow of the free core): $line"
  [ -n "$cg" ] && rmdir "$(dirname "$cg")" 2>/dev/null
done
exit "$bad"
