# w144-prove-play: prove it in play (score_w143 gap 2) and big bosses take amped damage

Branch `worktree-wf_658cea5d-f5c-2`, based on origin/main 529d7734. Nothing was deleted or removed: every change adds to the code that was there.
Every Godot run was wrapped in `flock /tmp/w137_godot.lock`.

## What a scorer can look at

| Proof | Where |
|---|---|
| Frames of the hero's own tank shot, its fire and the sedan he set alight (844x390, LOW, rendered under xvfb, C_FPS=7) | `w144-prove-play/c136_LOW_amp_tank_aim.jpg`, `..._amp_tank_0s.jpg` .. `_4s.jpg` |
| Frames of the hero's ULT (quantum MEGA BLAST) by finger: his fire, the car | `w144-prove-play/c136_LOW_amp_ult_pre.jpg`, `..._amp_ult_0s.jpg` .. `_4s.jpg` |
| The result card of the second job in a row with `STREAK x2  NEXT JOB +20% PAY` | `w144-prove-play/c136_LOW_job_card_1_streak.jpg` |
| The third job IN PLAY: the HUD's mission line with `STREAK x2  THIS JOB +20% PAY` under it | `w144-prove-play/c136_LOW_job_play_0.jpg`, `_1.jpg` |
| The probe's own notes for that run | `w144-prove-play/probe_LOW_log.txt` |

Runs:
- `tools/test.sh tests/test_w144_prove_play.gd` (headless, checks): RESULT PASS.
- Rendered (frames): `C_Q=0 C_FPS=7 C_SHOTS=<dir> xvfb-run -a -s "-screen 0 844x390x24" godot --rendering-method mobile --resolution 844x390 --path . res://tests/runner.tscn -- --test=res://tests/test_w144_prove_play.gd --timeout=1500`: RESULT PASS, window 844x390 = root 844x390.
- The critic probe has the same phases: `C_PHASES=...,amp,job` on `tests/dev_w136_critic.gd` (they are also at the end of its default phase list).

## 1. A probe phase where the hero does it himself (tests/w144_play_lib.gd)

Phase `amp`, every press a real finger (tests/w116_fingers.gd):
- He walks to a battle tank parked on the avenue, a finger on ENTER seats him, the right thumb swipes the view onto a sedan 34 m up the road (the turret follows the camera, 2.2-2.4 deg off), a finger on FIRE fires ONE shell.
- Rendered run: `FIRE by finger 1 shell(s), 3 blast(s) (the shell ord_tank_he r 10.5, ...), sedan hit true, set alight true, burning husk true, his own fires 3`. Frame 1 s: smoke and flames on the street ahead of his tank; 3 s: a burning husk between flame columns. The HUD reads TANK CANNON 40 -> 39 (his round).
- Then on foot with a sedan 10 m ahead: MORE by finger, ULT by finger: `cast true (ult_mega, quantum), the sedan 10 m away hit true, set alight true, burning husk true, his own fires 2`. Frames 1-3 s: flame columns around him and the wrecked car.
- "His own fire" is counted from BlastOps' burning fields whose source is the hero, his tank, or credited to him (`BlastTable._is_hero`).

Phase `job`: PAUSE, MISSIONS and the first board card are tapped by finger three times. Jobs 1 and 2 are ended by the runner's own `chapter_completed` signal (this is set-up: a whole job takes minutes of play). Their result card opens by itself. The second card shows `STREAK x2  NEXT JOB +20% PAY`, and NEXT is tapped by finger. Job 3 then runs in play, and the hero walks the street by the stick.

**New in the game (scripts/ui/hud.gd `streak_line()`):** while a board job runs on top of a streak, the mission line carries an amber `STREAK x2  THIS JOB +20% PAY` plate. Before this, the streak only showed on the result card after a job, so a frame taken during play could not show it.

## 2. Audio capture: bus levels recorded per event (tests/test_w144_audio_capture.gd)

Headless Godot runs the Dummy audio driver, and the Dummy driver still mixes: `AudioServer.get_bus_peak_volume_*_db` read real levels. The test mutes Music, Ambient and Voice at their buses. It sets off each event 18 m in front of the hero through `BlastTable.apply` (the path a weapon uses), three times each, and samples the SFX and Master bus every frame for 2.2 s. It records the peak (dB) and the energy (sum of linear peak^2 x s).

**Before (origin/main, recorded): a huge blast did NOT measure louder than a grenade.**

| event (r) | SFX peak | energy |
|---|---|---|
| gr_frag (9.0) | -14.2 dB | 0.027 |
| ord_tank_he (10.5) | -11.9 dB | 0.047 |
| ord_bomb_dumb (18.0) | -12.2 dB (+2.0 over the grenade; +0.8 in a single-shot run) | 0.053 (x1.98) |
| ord_air_qbomb (21.0) | -11.1 dB | 0.102 |

**Fix (scripts/audio/weapon_audio.gd `huge_gain_db`):** each blast of 15 m or more adds a flat, deep `boom` body. It is +3 dB at 15 m, rising to +5 dB at 24 m, and the w143 shock-wave distance law scales it. Smaller blasts (grenades, rockets, tank shells) sound as before. The body plays in the `boom` family, so the `bm_` gap does not drop it.

**After (three runs):**

| event | SFX peak | energy |
|---|---|---|
| gr_frag | -14.1 / -14.8 / -14.7 dB | 0.024 / 0.028 / 0.025 |
| ord_tank_he | -13.9 / -13.1 / -13.5 dB | 0.053 / 0.053 / 0.029 |
| ord_bomb_dumb | -10.5 / -10.3 / -10.4 dB | 0.118 / 0.103 / 0.115 |
| ord_air_qbomb | -10.4 / -10.5 / -11.1 dB | 0.104 / 0.115 / 0.109 |

- A huge blast now measures +3.6 to +4.5 dB over a grenade, with about x4 its energy.
- The Master bus peaks at -6.8 dB or lower, so the limiter is not clipping.
- The SFX bus compressor holds the loudest peaks near -10 dB, so energy separates the sizes more clearly than peak does.
- Fail-first: AC2 fails on the old weapon_audio.gd (`peak +2.0 dB (want 3.0), energy x1.98 (want 2.0)`).
- In play, the `amp` phase records the bus too. Rendered run: tank shell -11.1 dB / 0.123 (the shell plus the sedan blowing up); ULT -11.2 dB / 0.172. Probe notes start `audio in play:`.

## 3. Big bosses take meaningful amped damage (tests/test_w144_boss_amp.gd)

This is the critic probe's foes loop, unchanged: the carbine, FIRE held by finger, the view swiped onto centre() on each pass, 12 s.

**Fix A, verb bosses (scripts/enemies/verb_boss.gd, QUANTUM AMP CRACK):**
- The armour still takes a first hit down to x0.1 (test_new_enemies_bosses and test_verb_bosses unchanged and passing).
- Every armoured hit cracks the plate: the raw damage it soaks builds `amp_crack`, which reaches 1 after 6 % of max hp. The plate then lets lerp(0.1, 0.7) through.
- A heavy amped round (400 raw or more: a tank shell, a rocket, a quantum blast) pierces a sealed plate at x0.5.
- The plate seals at 0.2/s once the hits stop for 3 s.
- The verb stays the answer: exposed hits land x1.0. Phases, invulnerable beats and the BULWARK's shield are untouched. Sparks fly when a plate cracks fully open (pooled FX.burst).

**Fix B, boss shields (scripts/aliens/alien_creature.gd `shield_pass`):** the same crack applies to a boss's shield (the deep kraken's mantle while its arms live, the hive warden's dome). The shield still stops a first round to x0.12, cracks open to x0.5, and a heavy round passes at x0.4. Non-boss foes keep x0.12 (test_alien_world unchanged, passing).

**Before (score_w143 probe, 12 s):** smelter 8448 -> 8072 (4 %), hound 6336 -> 5983 (6 %), skimmer 6688 -> 6279 (6 %). The deep kraken lost 28-49 % in w143, and 17 % in one run of the new test before Fix B.

**After (same loop; three full runs plus three skimmer runs):**

| boss | lost in 12 s |
|---|---|
| em:smelter | 24-25 % |
| em:hound | 28-34 % |
| em:skimmer | 28-34 % (one outlier of 10 % in 7 runs, when the ram carried it off the aim) |
| sea_leviathan | 40-68 % |
| deep_kraken | 55-88 % |

All five are still alive at 12 s. Fights stay fights, as the pillar asks.

Fail-first: the test does not compile against the old verb_boss.gd and alien_creature.gd (`AMP_CRACK_ARMOR`, `AMP_PIERCE_HIT` and `shield_pass` are missing), so B1, R2, R3 and R5 fail. The w143 numbers above are the old behaviour.

## Tests (all RESULT PASS)

New:
- `test_w144_audio_capture` (13 checks)
- `test_w144_boss_amp` (21 checks)
- `test_w144_prove_play` (8 checks, headless and rendered)

Existing suites re-run unchanged, all PASS: `test_verb_bosses`, `test_new_enemies_bosses`, `test_alien_world`, `test_w143_missions_audio`, `test_w143_foe_damage`, `test_campaign_wiring`, `test_boss_rush`, `test_balance2`.

Old-code fails: AC2 (recorded numbers above); B1, R2, R3, R5 and J3 (members missing in the old scripts).

## Perf

`PERF_CHECK=1 tools/perf_report.sh 0 1 2`: exit 0, every tier verdict OK, and the air views PASS on all three tiers.

| tier | total draws | triangles |
|---|---|---|
| LOW | 94 (budget 100; was 95) | 138,412 |
| MED | 125 | 279,099 (budget 280k; was 278k, the same band, run to run) |
| HIGH | 143 | 388,628 |

What w144 adds to a frame:
- No mesh, material or light.
- One 2D HUD plate, and only while a board job runs on a streak.
- One extra flat audio voice per blast of 15 m or more.
- A one-shot pooled spark burst when a boss plate cracks fully open.

## Not done / honest gaps
- The two jobs before the streak frame are ended by the runner's signal (set-up), not played through. The third job, the one carrying the streak line, is in play.
- Audio is measured off the mixed bus under the Dummy driver; nobody listened to it.
- Rendered frames are LOW only, because the shared machine's lock queue was long. MED and HIGH use the same phases (`C_Q=1|2`).
- A startup SCRIPT ERROR in `HeroVerbs.find_target` (hero_verbs.gd:346, called from touch_controls `_grab_in_front`) shows once when the probe boots headless. It is pre-existing and not touched here.

## Checker (wave 144)

Reviewed the diff against origin/main 529d7734 (additions only: 27 files, 1073 lines added, 3 lines changed in place, no file removed) and ran every new test to the end under `flock /tmp/w137_godot.lock`.

### New tests, as the builder left them

| test | result | recorded |
|---|---|---|
| `test_w144_audio_capture` | PASS (13 checks) | gr_frag -14.7 dB / 0.029; ord_tank_he -12.2 dB / 0.043; ord_bomb_dumb -10.1 dB / 0.115; ord_air_qbomb -10.8 dB / 0.114 |
| `test_w144_boss_amp` | PASS (21 checks) | smelter 24 %, hound 28 %, skimmer 24 %, sea_leviathan 53 %, deep_kraken 67 % in 12 s |
| `test_w144_prove_play` (headless) | PASS (8 checks) | tank: 1 shell by finger, ord_tank_he r 10.5, sedan a burning husk, 3 own fires; ULT: ult_mega quantum, burning husk, 4 own fires; streak line `STREAK x2  THIS JOB +20% PAY` in play |

The frames in `w144-prove-play/` were looked at: `amp_tank_1s` (smoke and flames up the avenue ahead of his tank, TANK CANNON 39), `amp_ult_2s` (flame columns and the wrecked sedan), `job_card_1_streak` (`STREAK x2  NEXT JOB +20% PAY`), `job_play_0` (the amber `STREAK x2  THIS JOB +20% PAY` plate under `1/2  TAKE UP POSITION`, clear of the buttons). They show what the log says.

### Each test against the old code

| test | old code used | result |
|---|---|---|
| audio | `weapon_audio.gd` from origin/main | FAIL, AC2 only: ord_bomb_dumb +2.9 dB (want 3.0), energy x2.46. **Too close:** it failed by 0.1 dB, and the old code passed the energy bar of x2.0. See the fix below. |
| boss | the w144 constants set back to the old values (`AMP_CRACK_ARMOR` 0.1, `AMP_PIERCE` 0.1, `AMP_SHIELD_OPEN` 0.12, alien `AMP_PIERCE` 0.12), so the test compiles and the behaviour is the old one | FAIL, 6 of 21: R2, R5, smelter 4 %, hound 5 %, skimmer 3 % (want 15 %), deep_kraken 21 % (want 25 %). This is a failure on behaviour, not only "the member is missing". |
| prove_play | `Hud.streak_line()` made to return "" (the old HUD had no such line) | FAIL, J3 only: `the HUD carries the streak line: ''`. P1-P5, J1, J2 pass on the old code: they prove the play, they are not fail-first checks. |

The edits were made in the worktree for the run and restored with `git checkout`; `git status` was clean after.

### What the checker changed

1. `tests/test_w144_audio_capture.gd`: `HUGE_ENERGY_X` 2.0 -> 3.0 (stricter). Old code over 3 recorded runs (1 builder, 2 checker): the bomb is x1.98 to x2.46 a grenade's energy and +0.8 to +2.9 dB. New code over 5 runs (3 builder, 2 checker): x3.7 to x4.9 and +3.6 to +4.6 dB. With 2.0 the old code could pass on a lucky peak; with 3.0 it fails on energy every time. Re-run: new code PASS (bomb -10.7 dB / 0.106 against grenade -14.5 dB / 0.026 = +3.8 dB, x4.1); old code FAIL (`peak +2.7 dB (want 3.0), energy x2.29 (want 3.0)`).
2. `tests/test_w144_boss_amp.gd` R3: also asks that the heavy round lands at least 3 x what the sealed plate let through. Before, R3 compared the hit only with the `AMP_PIERCE` constant, so it would pass with the pierce tuned down to the armour. Re-run: PASS (21 checks).

No game code was changed by the checker.

### Corrections to the builder's report

- **The quantum bomb (r 21) is not louder than before.** Old code: -10.5 / -11.1 dB, energy 0.103 / 0.096. New code: -10.8 / -10.5 dB, energy 0.114 / 0.111. The SFX bus compressor already held it at that level. The audio fix is proven for the aircraft bomb (r 18) only: energy 0.059-0.067 -> 0.106-0.115. AC2 for `ord_air_qbomb` passes on the old code too.
- "Tests fail on the old code" for B1, R2, R3, R5 and J3 was by compile error. They are now confirmed to fail on behaviour (table above).
- The headless `test_w144_prove_play` run prints `SIZE MISMATCH window (0, 0), root (844, 390)` for both phases. That is the headless window; the rendered run in `probe_LOW_log.txt` has 844x390 for both.
- Skimmer: 4 checker runs gave 24, 26, 31 and 34 %. The builder's 10 % outlier (1 in 7) did not come back, but it would fail B1 (15 %), so B1 for the skimmer can fail about one run in ten.

### Existing suites re-run by the checker (all RESULT PASS)

`test_verb_bosses`, `test_new_enemies_bosses`, `test_alien_world`, `test_w143_missions_audio`, `test_w143_foe_damage`, `test_weapon_audio_v3`, and `test_energy_weapons_w134` (the one the builder did not run).

Not re-run by the checker: the perf gate (the builder's numbers stand: LOW 94/100 draws, MED 279,099/280k triangles; the checker changed two test files only), the rendered 844x390 frame run, `test_campaign_wiring`, `test_boss_rush`, `test_balance2`.
