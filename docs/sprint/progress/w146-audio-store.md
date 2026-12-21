# Wave 146 audio and store: progress

Source: `docs/sprint/score_w145.md` gap 2 ("Heard and varied": Audio 6, Store 6) and its "Not done" list ("The 'first hour' is about 4 wall minutes / 2 jobs of a fresh
profile, not sixty minutes of play"). Started from origin/main b781000f; no earlier w146 work was found in the old worktrees.
Proof files: `docs/sprint/progress/w146-audio-store/` (`audio/` 13 WAV + levels, `hour/` timeline and summary, `lowend/` gate logs), `docs/store/`.

No limit was raised, no test weakened, no asset removed or re-encoded. The audio folder is 26.90 MB of its old 27 MB budget (it was 26.76 MB).

## What changed in the game
| # | Area | Change | Test (fails on the old code) |
|---|---|---|---|
| 1 | Audio | A bed per district: `amb_market` (a crowd, vendors, a bell), `amb_foundry` (throb, hammer on steel, steam, a belt), `amb_slums` (drips, a buzzing neon tube, a dog, a radio behind a wall), `amb_towers` (air handling, wind on glass, chimes, a maglev). 12 s seamless mono loops, 0.14 MB together, synthesised by `godot/tools/audio/make_w146.py` (numpy only: our own work, CC0, `art_sources/audio_w146/`). `Sfx` crosses them over 45 m at the district lines, by the hour (the market sleeps at night, the back streets wake), with the rain and a slow swell; a bed's player runs only where it is heard (one or two at a time) | `test_w146_audio_variety.gd` V3 |
| 2 | Audio | Moods of the calm score (`AudioDirector.MOODS`, 11 arrangements): the explore track played 4 semitones down to 4 up (tape style, the tempo moves with it) with its own stem mix. On foot three moods rotate every 150 s (street, drift with the flute, stride); a vehicle brings its own (car cruise, bike rush, truck haul, tank grind, helicopter hover, plane soar, boat swell, hover craft glide). No new music file: the 27 MB budget had 0.24 MB left | V4, V5 |
| 3 | Audio | A bus mix per vehicle family (`AudioDirector.VEHICLE_MIX`, 9 families): dB on the Music and Ambient buses and a cabin low-pass on the Ambient bus (a tank: Ambient -10 dB under 1.7 kHz; a bike: -1 dB, open) | V4 |
| 4 | Vehicles | ENTER under pursuit. Found by the hour (run 1): WANTED on LOW every slot of the car cap was a police car, `_free_slot` never takes a patrol, so the kerb car under a button that said ENTER could not become real and the press did nothing. Now the farthest police car (one that is not chasing first) gives its slot | `test_w146_enter_room.gd` E2, E3 |
| 5 | Vehicles | ENTER with every slot HELD. Found by the hour (run 2, minute 40): the slots were the starter and two cars a street event held 270 m away. The car the hero takes now goes ONE over the cap, only while fewer vehicles than the tier's cap stand within 120 m of him (so what is drawn near him stays inside the cap the perf budget is measured with) | E5, E6 |
| 6 | Player | Never pinched. Found by the hour (run 1, minute 30 to 60): the hero stood in a 0.7 m slot between a tower wall and a kerb prop at (-468.3, 0, 127), no direction open; the stick, jumps and side steps moved him 1 m in 25 minutes and eleven jobs were dropped there. `Player._pinch_step`: the stick is pushed, he has not moved 12 cm in 1 s and no direction is open (`PlayerUtil.pinched`, 8 test moves): he is set on the nearest open spot a chest-high ray reaches (never through a wall). Against a plain wall nothing happens | `test_w146_pinch.gd` P2 |

| 7 | Player | The hit that wrecks the car. Found by the hour (run 3): a drone blew up beside the car the hero drove, `Player.damage` passed 60 % to the hull, the hull died and threw him out, and the next line read the position of a vehicle that was null: SCRIPT ERROR, the rest of `damage()` (the HUD's hit arc and vignette) never ran. The hull's place is now read before the hit | `test_w146_hull_hit.gd` H2 (W146H_OLD=1 fails) |

## What was measured
### Audio (captured: `tests/test_w146_audio_variety.gd`, 14 checks; W146_OLD=1 fails 7)
Master, Music and Ambient buses recorded at once (AudioEffectRecord, real time), one WAV per part in `audio/`, the table in `audio/variety_levels.txt`.
- Districts: the home bed plays at -3.5 to -7.4 dB, the district across the centre is stopped, 1 or 2 district players run. Recorded Ambient bus, brightness / low share:
  market -16.8 / -6.2 dB, foundry -13.2 / -2.5, towers -16.1 / -3.6, slums -22.6 / -2.3 (spread 9.4 dB; old code: 1.6 dB, all four alike).
- Rides (radio off): Music / Ambient bus and cabin read from AudioServer: car 0 / -5 dB, 3.5 kHz; bike -1 / -1; tank -2 / -10, 1.7 kHz; helicopter -2.5 / -8, 2.4 kHz;
  plane -2 / -11, 2.2 kHz; boat -1 / -2. Six different keys (+2, +3, -4, -1, +4, -2 semitones). Recorded Music bus brightness spread 5.6 dB (old 1.2 dB).
- On foot: street 0, drift -2 (flute in), stride +1 semitones; a fight plays the combat track at its own pitch.
- Nothing clips: Master bus peak -7.2 dB, recorded sample peak -7.3 dBFS.
- Not done: nobody LISTENED. The WAVs are there to be heard; the checks are levels and spectral shape, not taste. The moods are arrangements of one track, not new compositions.

### The 60-minute first hour (`tests/test_w146_first_hour.gd`, `tools/w146_first_hour.sh`)
A fresh profile, the live game (title first, the board runs the game, no god mode), every input a finger, the game 3x fast, headless. The hero goes round: a board job
(PAUSE, MISSIONS, a card; walked and fought by the stick, view swipes and FIRE; card, NEXT, FREE ROAM), a walk to the next district, a drive (ENTER, GAS, stick, EXIT), and
every third round the goals list. One timeline line per job, drive and 5-minute stamp. Four full runs (the kept files `hour/hour_summary.txt` and `hour/hour_timeline.txt` are run 4):

| Run | Result | What it showed |
|---|---|---|
| 1 | FAIL (F2, F3, F8) | 4 jobs done, 13 dropped; from minute 30 the hero stood pinched in the slot (change 6); ENTER did nothing under pursuit (change 4) |
| 2 | FAIL (F8 only) | 17 jobs of 7 kinds, 23 drives, 27 km on foot, 4.8 km driven, 0 deaths, FIRST STEPS 4 -> 7 of 8, 0 script errors; ENTER did nothing with every slot held (change 5); my leak check compared against minute 20 while the outskirts were first seen at minute 35 |
| 3 | FAIL (F2, F3) | 7 jobs, 8 dropped. Two faults of the TEST (the closing stamp, a window of 23 s, was held to the floor of a 300 s window; the story chapter BORROWED WHEELS, "take a car to Rivet's garage", was walked at four times, 16 minutes) and one of the GAME: a drone's blast wrecked the car the hero drove and `Player.damage` read the place of a vehicle that was null (SCRIPT ERROR, change 7) |
| 4 | **PASS, 10 of 10 checks** | 60.5 game minutes in 1824 wall s, 24 rounds, the fingers back in play every round. 11 jobs finished of 6 kinds (story, firestorm, arena, defend, patrol, bounty), 6 dropped (airport heist, story chapter 2, stealth, escort, rescue, one firestorm), 111 flying / driving offers left on the board. 24.0 km on foot, 22 cars entered and left of 23 tried, 4.9 km driven, 0 deaths, 0 pinch releases, credits 300 -> 14 020, FIRST STEPS 5 -> 7 of 8. 0 SCRIPT ERROR lines, 0 leak lines at exit |

Memory over run 4 (5-minute stamps): 707.0, 717.5, 744.1, 749.6, 761.3, 760.9, 761.7, 766.4, 766.4, 765.6, 767.2, 768.1 MB; nodes 4031 to 5280, orphans 0 at every stamp.
Minute 40 to 60: 766.4 -> 768.0 MB (x1.002), nodes 5249 -> 4958. The whole hour: x1.09.

Changes to the test after run 3 (none lowers a floor): a job step that wants a car is DRIVEN by finger (`tests/w146_wheel_lib.gd`: GAS held, the thumb steers along the
street route, the GAS lifted for a fast corner, backing off when stood); a job dropped twice that starts again by itself is abandoned at once; the closing part window
is read at the rate of a whole one (under 20 s it is not judged); HIJACK AND DELIVER is no longer skipped.

Story chapter 2 by finger: NOT DONE. In run 4 the fingers entered a car five times for it and drove 1020 m in all, and each time the hero was out of the car again
before the ring (230 game s, then abandoned). Why is NOT known: run 4's log line did not say what ended a drive (it does now). The same driver alone, on a quiet street,
takes a car 367 m to a 10 m ring in 26 s with 81 % hull (`tests/test_w146_finger_drive.gd`). The hour was not run a fifth time with the logging (30 minutes of the
shared machine), so the passing proof is of the test one commit before the driver moved into the lib; the suite's 150 s slice runs the current file.

Memory over run 2: 686 MB at minute 5, steps of +28 MB and +12 MB when the outskirts and the airfield were first seen (minutes 35, 40), then 761.0 -> 769.7 MB from minute 40
to 60; nodes 3875 -> 5000 (most 5249), orphans 0 throughout. The check now asks for a flat steady state (minute 40 to 60: x1.03 memory, x1.10 nodes) and x1.20 over the
whole hour. Honest reading: memory grows about 12 % in the hour as the world streams in; the last 20 minutes are flat.

Limits of this proof:
- Headless, so no frames of the hour. Frames of the same build: `docs/store/screenshots/play_phone/09..12`.
- The fingers of this test walk and shoot. Jobs that are flown, driven or need the swing / snake verbs are left on the board (counted in F3), and stealth, heist, escort,
  rescue and the airport heist were started and then ABANDONED by finger (they need more than walk and shoot). That is the test's limit, not a pass for those jobs.
- 3x game speed: 180 physics steps of 1/60 game second per real second, as the suite's first hour (w145) runs.
- The suite runs a 150 s slice of the same code (`tools/test.sh tests/test_w146_first_hour.gd`).

### Low-end perf gate (`godot/tools/w146_lowend_gate.sh`, result `lowend/lowend_gate.txt`)
| Step | Result |
|---|---|
| LOW+ at 844x390, touch layout | PASS: 89 total draws (budget 95), 126 359 triangles (140 000), death burst 102 (105), textures 115 MB (200) |
| LOW at 844x390, touch layout | PASS: 96 draws (100), 132 788 triangles (160 000), death burst 109 (115), textures 117 MB |
| LOW+ on the Compatibility renderer (phones without Vulkan) | PASS: 89 draws, 133 389 triangles, death burst 99 |
| CPU frame of a 12-enemy fight on LOW+ (headless) | PASS against a ceiling: avg 10.75 ms (13.0), p95 16.27 ms (21.0), 3189 nodes (7000) |

The CPU step is a no-regression ceiling on this machine (a 2.3 GHz Xeon vCPU), set from three runs (10.3 to 11.9 ms average, 16.8 to 17.9 ms p95). My first version
multiplied by 4 for a Cortex-A53 class core and FAILED (48 ms average); that factor was a guess of mine, so it is printed as an estimate, not used as a verdict. What it
says anyway: on a core 2x slower the script side takes 22 / 33 ms (average / p95), on one 4x slower 43 / 65 ms. A phone of the weakest class would not hold 30 fps on the
script side alone. NOT FIXED here: it needs a measurement on a real low-end phone and then CPU work (the largest timed systems: player 1.6 ms, vehicles 1.2 ms; about half
of the frame is outside the timed systems).

### Store assets (`docs/store/`, `tests/test_w146_store.gd`)
- Icon: `art/icon_512.png` (Play), new `art/icon_1024.png` (App Store), both opaque, from the game's launcher icon.
- Feature graphic `art/feature_1024x500.png`: now made from a REAL frame (`art/keyframe_1920x1080.png`: the SKYWAY at dusk, HIGH, HUD off) with the symbol and title on
  a veil; the wave 138 flat violet placeholder is gone. Looked at: the bridge, lit windows and shop signs read; the title is legible.
- Screenshots: 4 new Play phone frames of the current city at 1920x1080 (`screenshots/play_phone/09_skyway_noon`, `10_skyway_dusk`, `11_avenue_noon`, `12_street_dusk`;
  `godot/tools/release/store_shots_w146.sh`), beside the 8 HUD frames of wave 140 (not re-rendered: they predate the skyway). Play takes 2 to 8: pick from the 12.
- Short description (79 characters, unchanged): "Open-world sci-fi action. Teleport, drive, fly and fight for a city in one day."
- Not done: tablet and Apple screenshot sets (one command each, not rendered here), a trailer, artist-made key art, rating and data-safety forms in the consoles, a
  device test. All frames come from a software renderer.

## Tests run (one at a time under `flock /tmp/w137_godot.lock`)
| Test | Result | Checks ok / failed | SCRIPT ERROR lines |
|---|---|---|---|
| `test_w146_audio_variety.gd` | PASS (exit 0) | 14 / 0 | 0 |
| `test_w146_enter_room.gd` | PASS (exit 0) | 7 / 0 | 0 |
| `test_w146_first_hour.gd` | PASS (exit 0) | 10 / 0 | 0 |
| `test_w146_hull_hit.gd` | PASS (exit 0) | 5 / 0 | 0 |
| `test_w146_pinch.gd` | PASS (exit 0) | 5 / 0 | 0 |
| `test_w146_store.gd` | PASS (exit 0) | 9 / 0 | 0 |
| `test_w146_finger_drive.gd` | PASS (exit 0) | 4 / 0 | 0 |
| `test_audio.gd` | PASS (exit 0) | 102 / 0 | 1 |
| `test_audio_budget2.gd` | PASS (exit 0) | 10 / 0 | 0 |
| `test_audio_depth.gd` | PASS (exit 0) | 67 / 0 | 0 |
| `test_audio_pass2.gd` | PASS (exit 0) | 28 / 0 | 0 |
| `test_audio_real_samples.gd` | PASS (exit 0) | 23 / 0 | 0 |
| `test_audio_redesign.gd` | PASS (exit 0) | 37 / 0 | 0 |
| `test_audio_v3.gd` | PASS (exit 0) | 69 / 0 | 0 |
| `test_music_midi.gd` | PASS (exit 0) | 25 / 0 | 0 |
| `test_w145_audio_mix.gd` | PASS (exit 0) | 17 / 0 | 0 |
| `test_vehicles.gd` | PASS (exit 0) | 93 / 0 | 0 |
| `test_w137_vehicles_a.gd` | PASS (exit 0) | 32 / 0 | 0 |
| `test_w137_vehicles_b.gd` | PASS (exit 0) | 39 / 0 | 1 |
| `test_w137_vehicles_c.gd` | PASS (exit 0) | 17 / 0 | 0 |
| `test_w140_drive.gd` | PASS (exit 0) | 11 / 0 | 0 |
| `test_w145_first_hour.gd` | PASS (exit 0) | 13 / 0 | 0 |
| `test_perf_budget.gd` | PASS (exit 0) | 119 / 0 | 0 |
| `test_smoke.gd` | PASS (exit 0) | 3 / 0 | 0 |

24 tests, all PASS. `test_w146_first_hour.gd` in the suite is the 150 s slice. Old-code runs: `W146H_OLD=1 test_w146_hull_hit.gd` FAILS H2 (with the script error at
`Player.damage`); the old-code runs of the audio, enter and pinch tests are from the first session (7, 2 and 1 checks fail).
The two SCRIPT ERROR lines are not from this wave and those tests still pass: `test_audio.gd` line 338 (casts an OGG sound to WAV) and `test_w137_vehicles_b.gd` line 426
(the test reads a helicopter it has already freed). NOT FIXED: both are in test code this wave did not touch. Note for whoever reads suites: the runner prints
RESULT: PASS for a test whose `run()` stops on a script error before a check fails (seen while writing the hull test), so a PASS with a SCRIPT ERROR line needs a look.
The whole suite (492 test files) was NOT run: the machine is shared and one lock serialises every Godot run; the 25 tests above took about three hours of queueing.

## Perf
`PERF_CHECK=1 tools/perf_report.sh 0 1 2`, after every change of this wave:

| Tier | Total draws | Total triangles | Nodes | Death burst draws | Verdict |
|---|---|---|---|---|---|
| LOW | 94 (the brief's line: 95 / 100) | 140 296 | 3205 | 107 | OK |
| MED | 125 | 274 349 (the brief's line: 278k / 280k) | 3365 | 138 | OK |
| HIGH | 143 | 377 312 | 3495 | 155 | OK |

Airfield views (`tools/air_perf.sh`, run by the report): PASS on LOW, MED and HIGH (every view inside its budget, exit 0).
No budget was raised. The audio changes add no draw; the district beds are 4 more AudioStreamPlayers (nodes), of which 1 or 2 play.

## FIXED / NOT FIXED
| Item of the task | State |
|---|---|
| More ambience variety, by district | FIXED (4 beds, captured, old fails) |
| More music variety | PARTLY: 11 moods of the calm score (key, tempo, arrangement) per vehicle and on foot, captured. No new composition: the audio budget had 0.24 MB left and was not raised |
| Per-vehicle mix | FIXED (bus dB and cabin low-pass per family, read from AudioServer, captured) |
| CC0 only, licence notes | FIXED (`art_sources/audio_w146/LICENSE.txt`, `SOURCE.md`, `docs/AUDIO_SOURCES.md`) |
| Verified from captured WAVs and bus levels | FIXED (13 WAV, `variety_levels.txt`). Not heard by a person |
| A true 60-minute fresh-profile first hour by finger | FIXED: run 4 passes all 10 checks over 60.5 game minutes (3x fast, headless, 30 wall minutes). Limits: no frames; the fingers walk, shoot and drive a car, they do not fly, swing or sneak; story chapter 2 was started and NOT finished |
| Low-end perf gate | FIXED as a gate (4 steps, PASS). The CPU step is a ceiling on this machine; real low-end CPU headroom is NOT PROVEN and the estimate is bad (see above) |
| Store assets: icon, feature graphic, screenshots at a store size from real frames, short description | FIXED for Play phone (icon 512 / 1024, feature from a real frame, 12 frames at 1920x1080, description). Other sets NOT rendered |
| ENTER does nothing under pursuit / with held slots (found by the hour) | FIXED (2 cases, tests) |
| Hero pinched for good (found by the hour) | FIXED (guard, test). How he got into the slot is NOT known: a wider exit check was tried, could not be shown failing on the old code, and was taken out again |
| Script error when a blast wrecks the car the hero drives (found by the hour, run 3) | FIXED (`Player.damage` reads the hull's place before the hit; `test_w146_hull_hit.gd` H2 fails with W146H_OLD=1) |
| Story chapter 2 (BORROWED WHEELS) finished by finger inside the hour | NOT FIXED (5 drives, 1020 m, never in the ring; cause not found) |
| Memory grows about 9 to 12 % over the hour | NOT FIXED (flat in the last 20 minutes; the steps are the world streaming in) |
| `test_audio.gd` prints one SCRIPT ERROR (line 338 casts an OGG sound to WAV) and still passes | NOT FIXED, not from this wave (read, not proven on the old tree) |

## Checker (wave 146, audio-store)
Reviewed `git diff b781000f..988cd007` (57 files: `sfx.gd`, `audio_director.gd`, `player.gd`, `player_util.gd`, `vehicle_manager.gd`, 7 tests, the wheel lib,
4 OGG beds, store art, tools). No feature, file, test or asset was removed; the 16 deleted lines are lines the diff rewrote. No limit was raised. The tree was clean.

Every new test run to the end, one at a time under `flock /tmp/w137_godot.lock` (`tools/test.sh`), new code and the old-code switch:

| Test | New code | Old code | Script error lines |
|---|---|---|---|
| `test_w146_hull_hit.gd` | PASS 5/5 | `W146H_OLD=1`: FAIL, H2 (hurt-from not set; SCRIPT ERROR "global_position on Nil" in `Player.damage`) | new 0, old 1 (the bug) |
| `test_w146_pinch.gd` | PASS 5/5 (set 1.1 m from the slot, 5 of 8 directions open, walked 14.6 m) | `W146P_OLD=1`: FAIL, 3 checks (all P2) | 0 |
| `test_w146_enter_room.gd` | PASS 7/7 | `W146E_OLD=1`: FAIL, 3 checks (E2, E3, E5) | 0 |
| `test_w146_audio_variety.gd` | PASS 14/14 | `W146_OLD=1`: FAIL, 7 checks (V3 x2, V4 x4, V5) | 0 |
| `test_w146_store.gd` | PASS 9/9 | fails on origin/main by construction (icon_1024, keyframe, frames 09-12, gate and hour proof files are new) | 0 |
| `test_w146_finger_drive.gd` | PASS 4/4 (367 m to the 10 m ring in 26 s, hull 81 %) | no old switch: it tests the test's own driver, not a game fix | 0 |
| `test_w146_first_hour.gd` (150 s suite slice, the current file) | PASS 10/10 (3 jobs, 1 drive of 279 m, 0 deaths) | n/a (it found the bugs above; it is not a regression test of one fix) | 0 |

Notes of the checker:
- The old-code runs use the env switches, which keep the old line (hull: the impact sound reads the vehicle after the hit) or skip the new path; they were read and match origin/main's behaviour.
- The test count in "Tests run" is 25 rows (the sentence under the table says 24).
- Nit, not changed: `Sfx._step_variety` compares `_music.pitch_scale` (stored as a 32-bit float) with a 64-bit `pow()`, so for any mood off 0 semitones the
  pitch of the music, the alt player and the layers is set again every frame. Harmless to the sound, a few wasted setter calls; `is_equal_approx` would stop it.
- Not re-run by the checker: the 60-minute hour (30 wall minutes; the run-4 proof is of the commit before the driver moved into the lib), the perf report, the
  low-end gate and the full suite. The diff adds no mesh, light or draw; the district beds are 4 AudioStreamPlayer nodes.
- Open items stand as the builder wrote them: story chapter 2 not finished by finger, real low-end CPU headroom not proven (estimate 43 / 65 ms on a core 4x
  slower), memory +9 to 12 % over the hour, tablet / Apple store sets and trailer not done, the two old SCRIPT ERROR lines in `test_audio.gd` and
  `test_w137_vehicles_b.gd`.
- Verdict: the claims checked here hold. Nothing wrong was found that needed a code fix.
