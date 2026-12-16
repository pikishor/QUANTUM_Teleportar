# w143 missions and audio

Why W141/W142 did not move these two areas: the scorer's probe never ran a mission to its end, and it runs on the dummy audio driver, so nothing new in missions or audio was seen or heard ("World 5, Missions 4, Audio 4: nothing new seen or heard"). This wave adds the features AND the proof a scorer can open: frames at 844x390 and the game's own recorded mix.

## Proof a scorer can see (docs/sprint/w143_proof/)
- `tools/w143_proof.sh` runs the real main scene at 844x390 (Vulkan Mobile, LOW) with Godot Movie Maker on (`--write-movie`, `--fixed-fps 30`), so the mixed audio of the game is recorded, not only frames. Bot: `tests/bot_w143_missions_audio.gd`.
- Frames: `00_explore`, `01_board_story_hooks` (every card carries its Vael story hook), `02_start_hook` (the hook said as the job starts), `03_blast_small`, `04_blast_huge`, `04b_blast_huge_fire`, `05_payoff_card` (story outcome line), `06_second_job`, `07_payoff_streak` (STREAK x2, NEXT JOB +20% PAY).
- Audio: `w143_mix.ogg` (the 62 s recorded mix), `audio_proof.png` (spectrogram + loudness with every event marked), `audio_proof.txt` (numbers: onsets per blast, ring time, score level before and after), `events.txt` (game second of each event).

## What the recorded mix shows (docs/sprint/w143_proof/audio_proof.txt, run of 62 s, LOW)
- Grenade (radius 9) at 18 m: +9.6 dB over the mix, sub band +19.3 dB, above the mix by 6 dB for 5.2 s. Meteor (radius 18) at 30 m: +6.8 dB, sub band +14.2 dB, 5.1 s.
- Honest reading: the huge blast is NOT yet clearly louder at the hero's ears than the grenade. Peaks of both sit near -14 dBFS: the SFX bus compressor (threshold -12 dB) and the
  master limiter cap them, and the music/ambience under a running mission is loud (about -22 dBFS). The flat shock-wave layer (below) is in, but the mastering is the next lever
  (deeper explosion duck scaled by radius, or a sidechain-style duck of the music bus), not done this wave.
- Payoffs: peak -14.9 / -13.8 dBFS, the loudest non-blast moments of the run (cue + contract sound + surge).

## Audio (autoload/sfx.gd, scripts/audio/weapon_audio.gd)
- Blasts layer by radius (`WeaponAudio.blast_recipe`): sub thump (>=5 m), street tail (>=9), debris (>=12), collapse and distant echo (>=18), on top of the size file (bm_small..bm_huge). Layers reuse pooled Sfx voices (no new nodes, no new files).
- Shock wave (`WeaponAudio.blast_pressure_db`): from radius 9 m the sub thump is a flat voice, full within 1.5 x radius of the listener, -6 dB per radius beyond (floor -24), so an amped blast is felt across the street instead of rolling off like a pistol (found by the proof run).
- `Sfx.combat_surge`: a big blast or a mission payoff lifts bass/perc/lead over the state's mix and fades over 6 s (on top of the heat-driven explore/alert/combat states that already existed). Fix found by the proof run: the surge only faded while the stems ran and stuck at its last value otherwise; it now fades in `_step_surge` every frame.
- Engines, wind, city hum, rain, the four music tracks and ducking already existed on the SFX / Music / Ambient / Voice buses; unchanged.
- Licence: no new sound files. Every layer is an existing project sample (CC0 recordings from OpenGameArt / Kenney re-uploads, or self-generated), see docs/AUDIO_SOURCES.md.

## Missions (scripts/missions/mission_board.gd, mission_board_steps.gd, scripts/progress/mission_rewards.gd, scripts/ui/result_card.gd)
- Story hook per job type (the Vael and the cell), in the card brief and said when the job starts.
- Payoff: the result card says what the job did (`MissionBoard.OUTCOMES`, green line under the title) and shows the streak; streak pays +10% per job in a row (cap 50%), reset on a drop; the completion cue, the contract-complete sound and a music surge play.
- Varied objective: tier 1+ patrols can roll a patrol captain (elite) as the second step.

## Tests (each fails on the wave 142 code)
- `tests/test_w143_missions_audio.gd`: A1 layers by radius, A2 surge lifts and fades, A3 surge fades without a score, M1 hooks, M2 streak bonus, M3 captain variant.
- `tests/test_w143_payoff_touch.gd`: real fingers (touch_audit_lib, InputEventScreenTouch) at 844x390: tap a board card -> hook said; job done -> result card opens with the outcome; NEXT by finger closes it; second job -> STREAK x2, cue and surge.

## Not done
- perf_report not run: no new nodes, meshes or draws (layers use the existing pooled voices).
- No new CC0 downloads (the existing library covered every layer).

## Checker (wave 143)
- Diff reviewed against origin/main 4cc42159: 28 files added or changed, none deleted, no limit raised, no existing test or asset touched.
- New tests run to the end under the lock: `test_w143_missions_audio` PASS, `test_w143_payoff_touch` PASS (20 checks after the change below).
- Fail on the old code (autoload/ and scripts/ put back to origin/main, tests kept): both exit 2. They fail to compile there (`WeaponAudio.blast_recipe`, `layers_played`, `blast_pressure_db`, `MissionBoard.OUTCOMES` do not exist), so the failure is a compile failure, not a failed check.
- Existing tests re-run on HEAD, after the shock-wave change, to the end: test_missions_w137, test_mission_board, test_audio_depth, test_audio, test_rewards_progression, test_w137_audio, test_weapon_audio_v3: all PASS.
- Strengthened `test_w143_payoff_touch`: the builder's test set `board.streak = 1` by hand before the second job and never checked the pay. It now checks that the first finished job leaves a streak of 1 by itself, that job 1 pays its offer and job 2 pays its offer + 10%, and only then the STREAK x2 line. First attempt of this failed for a test-setup reason, not a game bug: a new game's FIRST JOB starts by itself after the first card, and the test's own abandon() of it resets the streak (as designed). The test now clears `first_pending`.
- `test_audio` prints "Invalid access to property 'data' on Nil" in `_pcm` (tests/test_audio.gd:90, called from `_simulate`). That test and the sound files are unchanged in this wave and its checks after that line still run and pass. Not run on origin/main, so "older than this wave" is by reading, not measured.
- Still open, as the builder said: the recorded mix does not show the radius-18 blast louder than the grenade (+6.8 dB against +9.6 dB). The two were recorded at different distances (30 m and 18 m), and it is not recorded whether audio_proof.txt was taken before or after the shock-wave change. Next step: re-record both at the same distance, then master (deeper duck by radius).
- Review notes, not changed: a radius-18 blast takes 5 of the 12 delayed-sound slots (`Sfx.PENDING`); two huge blasts inside a second leave 2 slots, and `_later` drops a sound silently when none is free. The streak lives for the session only (not saved).
- perf_report still not run this wave for this area (no nodes, meshes or draws added; not measured).
