GOAL: wave 145 wide checks (score_w144 gap 3). Capture the real audio mix (music, blasts, footsteps) as bus levels and a WAV and fix balance issues. Rerun drive, flight, MED and HIGH and the touch audit on this build and fix what fails. Fix the leaked RIDs at quit and the quit abort, the em:hound free error, the hero_verbs.gd:346 script error, the air gunship taking only 7 percent damage, the 35 px map column buttons and the goals list that did not scroll past 12 rows. Nothing removed.

Every Godot run was wrapped in `flock /tmp/w137_godot.lock`. Branch `worktree-wf_3716f4f9-f2f-3`, based on origin/main e28a7645. This log is written as the work goes, so a usage limit loses nothing: the STATUS table is always current.

## STATUS (updated as work lands)
See the table at the end of this file.

## What was found and changed (each with a test that fails on the old code)

1. **Audio mix, recorded.** `tests/test_w145_audio_mix.gd` plays the real main scene with fingers and records the Master bus (after the limiter) with an AudioEffectRecord: 4 parts of 4.5 s (music alone, footsteps, carbine, a tank shell and the quantum air bomb). Files: `w145-wide-checks/mix.wav` (17.5 s, a person can listen to it) and `mix_levels.txt`.
   - Balance issue found: the hero's own carbine measured LOUDER than the blasts (w144: carbine sample peak -4.5 dBFS, blasts -5.6; SFX bus -7.4 dB against -10.5). Cause: the blast bodies went through the SFX bus compressor, which holds down exactly the loudest thing in the game.
   - Fix (`scripts/audio/weapon_audio.gd`, `autoload/sfx.gd`): blast bodies play on their own BLAST bus, straight to Master (the limiter still stops clipping), following the SFX slider.
   - Now: music RMS -25.3 dBFS; steps SFX peak -18.2 dB over a Music mean of -22.2 (not buried); carbine rec peak -3.8 dBFS; blast rec peak -1.0 dBFS, Blast bus -3.8 dB, RMS -9.9 (15 dB over the music, music ducks 5.7 dB under it); Master never over -1.0 dB (no clipping). M7 fails with `W145_OLD=1`.
2. **Leaked RIDs at quit and the quit abort.** Three reference loops:
   - Cars v2: VehicleVisual <-> CarV2 (every car that left the world kept 4 shader materials: the "UniformBuffer leaked" lines). Now a weak reference (`car_v2.gd`). Test W6.
   - Snake kit: SnakeTraversal <-> swing / zip / climb / flight ("GodotShape3D leaked"). `SnakeTraversal.dispose()` on the hero's delete. Test W7.
   - Found in this resume by the FLY probe (quit in the air: "1 GodotShape3D leaked", "9 resources still in use", "Pages in use exist at exit in PagedAllocator"): the wing ropes hold the kit through their origin lambdas. `dispose()` now also lets go of the ropes and parts. Test W8 (fails with `W145_OLD_ROPES=1`: `w145-wide-checks/test_w145_wide_OLD_ROPES.txt`).
   - Result: drive, fly, MED probes and the touch audit all end with exit code 0, 0 "leaked at exit", 0 "still in use at exit" (`summary_run1.txt`, `summary_run2.txt`). w144: 188 UniformBuffer, 4 Texture, 3 TextureStorage.
3. **em:hound free error ("Parameter material is null").** A mesh node dressed with a material of its own and freed in the same frame. `scripts/common/mat_keep.gd` keeps such a material 3 frames past its node. `tests/test_w145_matnull.gd`: N4 fails on the old code (checker: N1 and N2 pass on the old code under the Dummy renderer, so they are guards only); N4 spawns and clears an em:hound at all three quality levels: 0 errors. MED probe: em:hound fought and freed, 0 material errors in the whole 79-foe run.
4. **hero_verbs.gd:346 script error.** The HUD polled `find_target()` before the hero was set up. Guarded. Test W1. 0 SCRIPT ERROR lines in every probe.
5. **Air gunship 7 percent.** In the probe's street a building stood between hero and gunship in 100 of 183 samples. The gunship now hunts (rushes the hidden arc, slows where it sees him), its hull cracks under sustained amped fire, and the aim assist tracks air targets. `tests/test_w145_gunship.gd`: 5440 -> 3930 (-28 %) by finger in 12 s headless; MED rendered probe: 5440 -> 3575 (-34 %), frame `c136_MED_foe_air_gunship.jpg`. w144: -7 %.
6. **Map column buttons 35 px.** Now 44 px (lowest measured 44), the open map passes the touch audit geometry. Test W2, frame `c136_MED_map_0.jpg`.
7. **Goals list did not scroll past 12 rows.** A finger dragged up the panel scrolls it (15 rows with the PLACES rows), the release presses no row, the last row routes the GPS. Test W4 (real touch events).
8. **Drive probe.** The probe read `CharacterBody3D.velocity` (never written by a vehicle), thought the car stuck every 2 s and backed off: 167 m in 40 s. It reads `Vehicle.vel` now: 705 m in 40 s by the GAS finger, top 22 m/s (`drive_probe.txt`, frames `c136_LOW_drive_04/08.jpg`).
9. **HIGH probe.** One run of all 79 foes does not fit the probe's 3200 s on lavapipe at HIGH (timed out at foe 49; the errors in that log all come after the timeout abort). `C_FOES=from:to` and steps `high1 high2 high3` in `tools/w145_wide_checks.sh` run it in three parts.

## Runs on this build

All on lavapipe under xvfb at 844x390 (rendered) or headless, each wrapped in the shared lock. Files in `docs/sprint/progress/w145-wide-checks/`.

| Run | Result | Exit | Script errors | "material is null" | Leaked at exit | Evidence |
|---|---|---|---|---|---|---|
| Audio mix capture (headless, real mix) | PASS | 0 | 0 | 0 | 0 | `mix.wav`, `mix_levels.txt` |
| Touch audit (6 tests, real touch events) | 6/6 PASS, rerun after the last map change | 0 | 0 | 0 | 0 | `summary_run1.txt`, `regression_final.txt` |
| DRIVE, LOW, sedan by the GAS finger | PASS, 705 m in 40 s, top 22 m/s | 0 | 0 | 0 | 0 | `drive_probe.txt`, `c136_LOW_drive_04/08.jpg` |
| FLY, LOW, 3 places x 2 hours, to 400 m | PASS | 0 | 0 | 0 | 0 (before the fix: 1 shape, 9 resources) | `fly_probe.txt`, `fly_probe_before_fix.txt`, 3 frames |
| MED: walk, map by finger, 79 foes | PASS, 69 dropped, 10 bosses alive and hurt | 0 | 0 | 0 | 0 | `med_probe.txt`, 5 frames |
| HIGH: walk, map, 79 foes in 3 parts | 3/3 PASS, 69 dropped, 10 alive and hurt | 0 | 0 | 0 | 0 | `high_probe.txt`, `summary_run3_high.txt`, 4 frames |
| Perf gate `PERF_CHECK=1 tools/perf_report.sh 0 1 2` | exit 0: LOW 97/100 total draws, MED 278,153/280,000 triangles, HIGH OK, air views PASS at all 3 tiers | 0 | | | | `perf.txt` |

Perf note: LOW total draws read 94 to 98 across the w143 / w144 logs for the same view; this change adds no draw (no new mesh, light or HUD item in play). No budget was raised.

Regression (headless, this build): test_w145_wide, test_w145_gunship, test_w145_matnull, test_w145_audio_mix, test_w144_audio_capture, test_w144_boss_amp, test_w144_stability, test_w144_prove_play, test_w144_goals_touch, test_w143_blast_proof, test_w143_missions_audio, test_w143_foe_damage, test_aim_assist, test_boss, test_boss_rush, test_cars_v2, test_cars_v2_traffic, test_map_screen, test_map_no_freeze, test_menus_map_quality, test_weapon_audio_v3, test_w137_audio, test_audio_v3, test_new_enemies_bosses, test_verb_bosses, test_flight_cost_w116, test_world (node limit), test_integration, test_smoke, the 4 touch audit tests: all PASS.

Found by this regression and fixed:
- `test_map_no_freeze` failed 64 checks: the headless window is 64 x 64 over a 1280 px canvas, so the 44 real px bar came out as 880 canvas units and CLOSE covered the right edge. `MapScreen._canvas_per_px()` now ignores a window under 200 px and holds the factor to 4. PASS after.
- `test_w144_audio_capture` AC2 failed (aircraft bomb only +1.2 dB over a grenade): it read the SFX bus alone and the bomb's body now plays on the BLAST bus. The test reads the louder of the two effect buses; its bars are unchanged (3 dB, x3 energy). Now +11.4 dB, x19.5 energy.

Not stable, not caused by this work: `test_w144_hero_anim` check "[#2] backward, away from the gun" passed 5 of 7 runs (2.0 to 5.4 cm against a 3 cm bar; it samples one frame at the kick). `test_snake_traversal` failed once under heavy load (its own note says the real flight fails in loaded runs) and passed twice after. Neither test was changed.

Not done: the full 478-test suite and CI were not run (the shared machine gave about one test per 5 minutes for most of this session). `test_boss`, `test_verb_bosses` and `test_w144_prove_play` pass but still print "1 resources still in use at exit" from their own set-up; that is a test-scene leak, not checked further. The mix was measured and written to a WAV, not listened to by a person.

## STATUS

| Item | Status | Proof |
|---|---|---|
| Real audio mix captured (bus levels and WAV) | FIXED | `mix.wav`, `mix_levels.txt`, test_w145_audio_mix M1 to M7 |
| Mix balance (carbine was louder than a blast) | FIXED | M7 fails with W145_OLD=1; blast -1.0 dBFS against carbine -3.8 |
| Drive rerun | FIXED (probe bug fixed, 705 m) | `drive_probe.txt` |
| Flight rerun | FIXED (leak at quit found and fixed) | `fly_probe.txt`, test W8 |
| MED rerun | PASS | `med_probe.txt` |
| HIGH rerun | PASS (in 3 parts) | `high_probe.txt` |
| Touch audit rerun | PASS 6/6 | `regression_final.txt` |
| Leaked RIDs at quit and the quit abort | FIXED in every probe run (0 lines, exit 0) | tests W6, W7, W8; summaries |
| em:hound free error | FIXED | test_w145_matnull, MED / HIGH probes 0 errors |
| hero_verbs.gd:346 script error | FIXED | test W1, 0 SCRIPT ERROR in all runs |
| Air gunship 7 percent | FIXED: 28 % headless, 34 % MED, 36 % HIGH in 12 s | test_w145_gunship, probe logs, 2 frames |
| Map column buttons 35 px | FIXED: 44 px | test W2, `c136_MED_map_0.jpg` |
| Goals list scroll past 12 rows | FIXED: 15 rows, drag scrolls | test W4 |
| Full suite / CI | NOT RUN | |

## CHECKER (wave 145, wide-checks)

Reviewed the whole diff against origin/main e28a7645 (57 files, +1866 / -27). Nothing removed, no limit raised, no test bar lowered. Every Godot run under `flock /tmp/w137_godot.lock`. Evidence in `w145-wide-checks/checker/`.

**New tests, run to the end, then on the old code** (`checker/new_tests_and_old.txt` and the `*_OLD*.txt` files):

| Test | This build | Old code | What fails on the old code |
|---|---|---|---|
| test_w145_wide | PASS 25/25 | W145_OLD=1: FAIL 11 of 25 | W2 (16 controls at 35 px), W4 (9 rows, no scroll), W6, W7, W8 |
| test_w145_wide, ropes only | | W145_OLD_ROPES=1: FAIL 2 of 25 | W7, W8 (the kit stays alive with the wings out) |
| test_w145_wide, W1 | | hero_verbs.gd of e28a7645 swapped in: FAIL 1 of 25 | W1: "Invalid access to property 'global_position' on Nil" |
| test_w145_gunship | PASS: gunship -34 % in 12 s | W145_OLD=1: FAIL 1 of 6 | A1: gunship -3 %, hurt in 5 of 61 passes |
| test_w145_matnull | PASS 7/7 | W145_OLD=1: FAIL 1 of 7 | N4 only (1 "material is null" when the scene is freed) |
| test_w145_audio_mix | PASS 17/17 | W145_OLD=1: FAIL 1 of 17 | M7 |

**Corrected (committed 3cc1ee91):** test_w145_matnull and this log said N1 and N2 fail on the old code. They do not: with the keeper off they pass under the headless Dummy renderer. They are now labelled as guards, and N4 carries the "[old fails]" label. Only labels and comments changed. No check, bar or step changed.

**Regression, 49 related tests, one at a time on this build** (map, goals, snake, cars, aim, audio, hero verbs, boss, smoke, integration, touch audit; `checker/regression_49.txt`): 49/49 PASS, every exit code 0. This includes test_map_no_freeze, test_w144_audio_capture (AC2 +12.6 / +13.6 dB), test_w144_hero_anim and test_snake_traversal. The full 478-test suite and CI were still not run.

**Leaks at quit in headless tests:** 7 of the 49 still print leak lines. I ran the same 7 tests on origin/main (a detached e28a7645 checkout; `checker/leaks_origin_main.txt`). Every one leaked more there: test_snake_combat 6 lines (92 materials, 4 shaders, 3 textures, 1 shape, 20 resources) against 3 now (1 GodotShape3D, 6 resources), test_snakes_w139_gate 6 against 1, test_w137_audio_scene 6 against 2, test_boss, test_verb_bosses, test_hero_verbs and test_w138_integration_radio 3 against 2 each. None of these leaks is new, and every count went down. test_snake_combat still leaks 1 GodotShape3D, so one snake kit outlives that test. A likely holder is the static `SnakeWarm._tendrils` (scripts/quantum/snake_warm.gd). I did not fix it.

**Perf gate, rerun on this build** (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`): exit 0 (`checker/perf.txt`). LOW total draws are 97/100 and MED triangles 278,153/280,000, the same as the builder measured. HIGH is OK, and the air views PASS at all 3 tiers. On origin/main, measured the same way, LOW total draws are 98 (visible 82 against 81 now), so this work does not raise the LOW draws. The 95 quoted in the task is not what origin/main measures.

**Review notes, no change made:**
- Blast bodies on the new BLAST bus skip the SFX bus's effects. That bus copies the SFX volume (slider and ducks) only when a body starts, so a duck that begins during a long body does not reach it.
- When two explosion_small shock waves come within 70 ms, the second one now plays nothing on that path. This is by design (a cluster counts as one wave).
- MatKeep runs one GDScript callback for every node removed from the tree. That is cheap, but it covers every node in the game.
- The gunship fix also moves the hero's view while FIRE is held on a flying enemy (AimAssist._track_air, at most 1.4 rad/s). That is an assist change the player feels; it is not damage only.
