#!/usr/bin/env bash
# Wave 143 proof run: the real game at 844x390 (Vulkan Mobile, software), Movie Maker on (--write-movie, --fixed-fps 30) so the MIXED AUDIO of the game is recorded, not only frames.
# A Mission Board job from offer to payoff, a grenade and an ultimate blast, a second job for the streak (tests/bot_w143_missions_audio.gd).
#   tools/w143_proof.sh [out_dir]      default ../docs/sprint/w143_proof
# Writes: the PNG frames the bot names, events.txt (game seconds of each event), w143.wav (the mix), audio_proof.png (spectrogram + loudness with the events marked),
# audio_proof.txt (the numbers). The AVI is deleted afterwards (disk). Wrap it in flock on the shared machine: flock /tmp/w137_godot.lock tools/w143_proof.sh
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:-../docs/sprint/w143_proof}")"
mkdir -p "$OUT"
W143_OUT="$OUT" BOT_RES=844x390 QUALITY="${QUALITY:-0}" BOT_TIMEOUT="${BOT_TIMEOUT:-3000}" BOT_USER_ARGS="--touch" \
  ENGINE_ARGS="--write-movie $OUT/w143.avi --fixed-fps 30" \
  tools/bot.sh res://tests/bot_w143_missions_audio.gd "$OUT/seq" 1000000 1 | grep "^W143" | tee "$OUT/events.txt"
ffmpeg -loglevel error -y -i "$OUT/w143.avi" -vn -ac 2 -ar 48000 -c:a pcm_s16le "$OUT/w143.wav"
rm -f "$OUT/w143.avi"
python3 -I tools/audio/w143_audio_proof.py "$OUT"
ffmpeg -loglevel error -y -i "$OUT/w143.wav" -c:a libvorbis -q:a 3 "$OUT/w143_mix.ogg" && rm -f "$OUT/w143.wav"
