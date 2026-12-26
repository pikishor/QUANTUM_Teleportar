#!/usr/bin/env bash
# Wave 149: the store trailer from REAL PLAY with the game's own music and sound (tests/dev_w149_trailer.gd): the phone HUD on, every move a finger on the touch
# controls (sprint, a street fight with FIRE and QUANTUM PULSE, a car taken and driven, a singularity frag at night; the "fly" scene, a helicopter boarded and
# flown, is in the script but did NOT work in two takes: ENTER took another vehicle, so the default leaves it out). Godot's Movie
# Maker (--write-movie, fixed 30 fps) records the picture and the mixed audio of the same run; ffmpeg keeps the stretches the script names (W149CUT) and joins them.
# Nothing is added afterwards: no other music, no captions, no effects but a 0.1 s audio fade at each cut and a fade to black at the end.
#   godot/tools/release/trailer_w149.sh        docs/store/trailer/trailer_w149_1280x720.mp4 + trailer_w149_poster.jpg + trailer_w149.txt
#   TRAILER_RES=1920x886   QUALITY=0|1|2 (default 1 = MED)   TRAILER_OUT=<dir>   W149_SCENES=run,fight (a subset)   TRAILER_REUSE=1 TRAILER_RAW=<dir> (keep the scenes already there)
# Software Vulkan: a scene takes 3 to 8 minutes, each in its own run of the game. Exit 1 when a scene is missing, a frame is flat or the sound track is silent.
set -uo pipefail
cd "$(dirname "$0")/../.."
RES="${TRAILER_RES:-1280x720}"
OUT="$(realpath -m "${TRAILER_OUT:-../docs/store/trailer}")"
RAW="${TRAILER_RAW:-$OUT/.raw149}"
BIN="$(tools/get_godot.sh)"
Q="${QUALITY:-1}"
[ -n "${TRAILER_REUSE:-}" ] || rm -rf "$RAW"; mkdir -p "$RAW/home" "$OUT"
want="${W149_SCENES:-run,fight,drive,blast}"
: > "$RAW/list.txt"
total=0
desc=""
# one run of the game per scene: each holds the shared machine's lock for a few minutes only
for name in $(echo "$want" | tr ',' ' '); do
  if [ -n "${TRAILER_REUSE:-}" ] && [ -s "$RAW/seg_$name.mkv" ]; then                 # TRAILER_REUSE=1: a scene already filmed into $RAW by an earlier run is kept (one scene failed: only that one is filmed again)
    d=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$RAW/seg_$name.mkv" | awk '{ printf "%.3f", $1 }')
    echo "trailer_w149: scene $name kept from the earlier run ($d s)"
    echo "file 'seg_$name.mkv'" >> "$RAW/list.txt"
    total=$(awk -v t="$total" -v d="$d" 'BEGIN { printf "%.3f", t + d }')
    desc="$desc $name ${d}s,"
    continue
  fi
  W149_SCENES="$name" XDG_DATA_HOME="$RAW/home" flock "${W146_LOCK:-/tmp/w137_godot.lock}" timeout "${BOT_TIMEOUT:-1500}" xvfb-run -a -s "-screen 0 ${RES}x24" "$BIN" --rendering-driver vulkan \
    --rendering-method mobile --write-movie "$RAW/raw_$name.avi" --fixed-fps 30 --resolution "$RES" --path . res://tests/runner.tscn -- --test=res://tests/dev_w149_trailer.gd --timeout=1400 --quality="$Q" \
    > "$RAW/run_$name.log" 2>&1
  grep -E "^W149|FAIL|SCRIPT ERROR|^RESULT" "$RAW/run_$name.log" | grep -v "Compile Error" | head -20
  c="$(grep "^W149CUT $name " "$RAW/run_$name.log" | tail -1)"
  if [ -z "$c" ] || [ ! -f "$RAW/raw_$name.avi" ]; then echo "trailer_w149: FAIL scene $name was not filmed"; exit 1; fi
  # a scene whose own checks failed, or that threw script errors, is not a take (the first drive take had a car without a model and was cut in all the same)
  if grep -q -E "^RESULT: FAIL|SCRIPT ERROR" "$RAW/run_$name.log"; then echo "trailer_w149: FAIL scene $name: a check failed or a script error (see $RAW/run_$name.log)"; rm -f "$RAW/raw_$name.avi"; exit 1; fi
  read -r _ _ a b <<< "$c"
  ss=$(awk -v a="$a" 'BEGIN { printf "%.3f", a / 30.0 }'); d=$(awk -v a="$a" -v b="$b" 'BEGIN { printf "%.3f", (b - a) / 30.0 }')
  ffmpeg -hide_banner -loglevel error -y -ss "$ss" -t "$d" -i "$RAW/raw_$name.avi" -af "afade=t=in:d=0.1,afade=t=out:st=$(awk -v d="$d" 'BEGIN { printf "%.3f", d - 0.1 }'):d=0.1" \
    -c:v libx264 -preset fast -crf 14 -pix_fmt yuv420p -r 30 -c:a pcm_s16le -ar 48000 -ac 2 "$RAW/seg_$name.mkv" || { echo "trailer_w149: FAIL ffmpeg cut $name"; exit 1; }
  rm -f "$RAW/raw_$name.avi"
  echo "file 'seg_$name.mkv'" >> "$RAW/list.txt"
  total=$(awk -v t="$total" -v d="$d" 'BEGIN { printf "%.3f", t + d }')
  desc="$desc $name ${d}s,"
done
name="trailer_w149_${RES}.mp4"
ffmpeg -hide_banner -loglevel error -y -f concat -safe 0 -i "$RAW/list.txt" -vf "fade=t=out:st=$(awk -v t="$total" 'BEGIN { printf "%.2f", t - 0.7 }'):d=0.7,format=yuv420p" \
  -af "afade=t=out:st=$(awk -v t="$total" 'BEGIN { printf "%.2f", t - 0.7 }'):d=0.7" -c:v libx264 -preset slow -crf "${TRAILER_CRF:-23}" -c:a aac -b:a 160k -movflags +faststart "$OUT/$name" \
  || { echo "trailer_w149: FAIL ffmpeg join"; exit 1; }
ffmpeg -hide_banner -loglevel error -y -ss 6 -i "$OUT/$name" -frames:v 1 -q:v 3 "$OUT/trailer_w149_poster.jpg"
# honest checks on the finished file: no flat picture, and a sound track that is really there
mkdir -p "$RAW/chk"
ffmpeg -hide_banner -loglevel error -y -i "$OUT/$name" -vf "fps=1,scale=320:180" "$RAW/chk/f_%03d.png"
python3 -I - "$RAW/chk" <<'PY' || { echo "trailer_w149: FAIL a flat frame"; exit 1; }
import glob, os, sys
from PIL import Image
bad = 0
files = sorted(glob.glob(os.path.join(sys.argv[1], "f_*.png")))
for f in files[:-1]:
    if len(Image.open(f).convert("RGB").getcolors(maxcolors=100000) or []) < 1500:
        print("flat frame", os.path.basename(f)); bad = 1
sys.exit(bad)
PY
loud="$(ffmpeg -hide_banner -nostats -i "$OUT/$name" -af ebur128 -f null - 2>&1 | grep -A8 "Summary" | grep -E "I:|LRA:" | xargs)"
mean="$(ffmpeg -hide_banner -nostats -i "$OUT/$name" -af volumedetect -f null - 2>&1 | grep -E "mean_volume|max_volume" | sed 's/.*] //' | xargs)"
mv="$(echo "$mean" | sed -n 's/.*mean_volume: \(-\{0,1\}[0-9.]*\) dB.*/\1/p')"
awk -v m="${mv:--99}" 'BEGIN { exit !(m > -45.0) }' || { echo "trailer_w149: FAIL the sound track is silent ($mean)"; exit 1; }
{
  echo "QUANTUM Teleportar store trailer (wave 149): real play with the game's own music and sound"
  echo "file: $name, $RES, 30 fps, ${total} s, H.264 yuv420p + AAC stereo 48 kHz"
  echo "scenes:${desc%,}"
  echo "sound: the game's own mix recorded by the engine's Movie Maker in the same run ($loud; $mean). Nothing was added or replaced afterwards. NOBODY HAS LISTENED TO IT: it was checked by numbers only."
  echo "source: tests/dev_w149_trailer.gd, tier $( [ "$Q" = 2 ] && echo HIGH || { [ "$Q" = 1 ] && echo MED || echo LOW; } ), software Vulkan (lavapipe), the phone HUD on, every input a finger on the touch controls"
  echo "staged: the place and hour of each scene, the enemies of the two fights (spawned ahead of the hero, they shoot back; his health is refilled so the film is not cut by a death), the car at the kerb$( [[ ",$want," == *",fly,"* ]] && echo ", the helicopter on the avenue" )"
  echo "each scene is its own run of the game from a new game, so the chapter card and the first radio lines show at the start of each"
  echo "not a phone: the picture comes from a software renderer on a PC, at a fixed 30 frames of game time a second, so it shows no real frame rate"
  echo "made by: godot/tools/release/trailer_w149.sh"
} > "$OUT/trailer_w149.txt"
cat "$OUT/trailer_w149.txt"
[ -n "${TRAILER_KEEP_RAW:-}" ] || rm -rf "$RAW"
