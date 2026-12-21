# w146-more-fights progress (score_w145 gap 3: Missions, Combat, Vehicles, Controls 7)

Branch `worktree-wf_20ff7b92-c62-3`, based on origin/main b781000f. Nothing removed; the city, the map, the job list and every old test untouched.

## Work items
| # | Item | Code | Test (fails on old code) | State |
|---|---|---|---|---|
| 1 | Smelter and colossus lose meaningful hp in 12 s | `verb_boss.gd` SMELTER OVERHEAT (open plate soaks heat, vents, exposed 3 s); `roster_boss.gd` colossus hull cracks like the gunship's (`ground_amp`) | `test_w146_boss_soft.gd` S1, S2 (`W146B_OLD=1`) | DONE: PASS (smelter -38 %, colossus -45 %); old FAIL (-23 / -26 %) |
| 2 | FIRESTORM gets a verb beyond shooting: HURL | `hero_verbs.gd` (fuel truck always grabbable, impact lights the line), `touch_controls.gd` (GRAB shows from 13 m for a fuel truck), `firestorm_steps.gd` (HURL hint, `hurled` count) | `test_w146_firestorm_hurl.gd` U1, U4, U5 (`W146F_OLD=1`) | DONE: PASS U1..U6; J7 old FAIL |
| 3 | Heli / tank HUD trimmed like the on-foot MORE tray | `touch_controls.gd` VEH_EXTRAS (VIEW, ARMS, SHELL) fold into MORE 12 s after boarding; MORE brings them back; tray folds itself | `test_w146_vehicle_hud.gd` V2, V4 (`W146V_OLD=1`) | DONE: PASS (gunship 10 -> 8 discs, tank 10 -> 7); old FAIL V2, V4 |
| 4 | More job kinds played by finger: a driving job and an air job | `tests/w146_jobs_lib.gd`, probe phase `jobs` in `dev_w136_critic.gd` | `test_w146_more_jobs.gd` J1..J9 | DONE: PASS J1..J9 |
| 5 | A heli set down on a ledge is landed (HELI RESCUE timed out at the climbers with the craft at rest: AGL ray sees the world layer only) | `world_steps.gd` `land_on_any_floor` | `test_w146_landed.gd` L1 (`W146L_OLD=1`) | DONE: PASS; old FAIL L1 |

## Log
- Resume note: if a usage limit stops this run, continue from the last commit on this branch; the table above says what is left. Godot runs wait on `flock /tmp/w137_godot.lock` (another agent held it for its 55 min first-hour run at the start).
- Boss baseline on old code (`W146B_OLD=1`, headless, carbine by finger 12 s): em:smelter 8448 -> 6616 (-22 %), mech_colossus 6400 -> 4737 (-26 %). First fix pass: colossus -45 %, smelter -26 % (overheat too slow; tuned OVERHEAT_FRAC 0.08 -> 0.04, OVERHEAT_TIME 2.6 -> 3.0 s, re-run pending).
- Resume run (after the usage limit): smelter overheat re-tuned. Bottleneck was hit count, not armour (55 hits in 12 s, most already exposed), so the vented core now takes OVERHEAT_MULT x1.4 while exposed only by the overheat, and every soaked round heats it (open plate x1, sealed x0.5), OVERHEAT_FRAC 0.04, OVERHEAT_TIME 3.5 s.
  `test_w146_boss_soft.gd`: PASS (smelter 8448 -> 5224, -38 %, overheated 2 x; colossus 6400 -> 3526, -45 %; both still standing). `W146B_OLD=1`: FAIL S1 (-23 %) and S2 (-26 %).
  Regression: test_verb_bosses PASS, test_boss PASS, test_new_enemies_bosses PASS, test_w144_boss_amp PASS (one run FAILed on em:skimmer 14 % vs 15 %: the hover skimmer is not touched by this change and passed 34 % / 28 % on reruns; flaky aim on a hover boss, pre-existing).
- `test_w146_firestorm_hurl.gd`: PASS U1..U6 (2 of 3 fuel trucks torched by one HURL, 0 shots).
- Fixed parse errors: `test_w146_vehicle_hud.gd` (`if not TestLib.check(...)` on a void), `w146_jobs_lib.gd` (untyped `:=` from a dynamic call).
- `test_w146_vehicle_hud.gd`: PASS 16 of 16 after the test stopped boarding a passing street car (the gunship V1 "in sport"); `W146V_OLD=1`: FAIL V2 and V4 for both crafts (10 discs stay).
- `test_w146_more_jobs.gd` (run direct, 900 s; `tools/test.sh` caps at 150 s): PASS J1..J9. HIJACK AND DELIVER driven by finger 345 m, 2 of 2 steps, card pays 500; HELI RESCUE flown 4 of 4 steps (ENTER, fly to the climbers, land and hold, fly to the hospital, land), 3 landings, top 164 m, card pays 1429; FIRESTORM: one HURL lights 2 of 3 trucks, then 3 of 3 steps fought, paid 840; 0 deaths, 0 step fails, orphans 0. `W146F_OLD=1 J_PARTS=fire`: J7 FAIL.
  Lib fixes on the way: untyped `:=` parse errors, the thumb steers round a blocked door (the heli pad rim), the hero leaves the HIJACK car before the airport, the HURL walk counts its steps, the landing is logged every 6 s.
- Game bug found by the air job and fixed: the h_medic sat 3 m from the climbers' ring, not airborne, 0 m/s, but AGL read 8.0 (the ray misses the ledge), so the step said LAND IN THE RING for 4 minutes and timed out. `WorldSteps.landed` now accepts a craft at rest on any floor. `test_w146_landed.gd` PASS, `W146L_OLD=1` FAIL L1.
- Regression (headless, all PASS): test_air_w126, test_air_w126_b, test_hero_verbs, test_touch, test_touch_audit, test_w137_touch_layout, test_w145_firestorm, test_w145_hud_declutter, test_touch_buttons_r7, test_hud_gameplay, test_verb_bosses, test_boss, test_new_enemies_bosses, test_w144_boss_amp.
- Frames (xvfb, 844x390, Vulkan Mobile, LOW) in `docs/sprint/progress/w146-more-fights/`: `w146_vhud_*` (gunship / tank at boarding, base after the fold, tray open), `w146_hurl_*` (GRAB shown, lifted, thrown, impact, burning), `c136_LOW_d_*` (HIJACK board, seated, driving, card), `c136_LOW_a_*` (HELI RESCUE pad, seated, flight, three landings incl. HOLD STILL at the climbers, card), `c136_LOW_f_*` (FIRESTORM board, HURL, fight, dump blast, card). Rendered jobs run: PASS J1..J9 (`jobs_rendered.log`; one ObjectDB "leaked at exit" warning, as in the w145 mission run).
- Perf gate `PERF_CHECK=1 tools/perf_report.sh 0 1 2`: exit 0. LOW total draws 96 / 100, MED total triangles 274k / 280k, HIGH OK; AIR views PASS on all three tiers (LOW heli 93 draws, tank9 96, budget 100 + touch layer).

## Checker (wave 146)

Reviewed the game-code diff (verb_boss, roster_boss, hero_verbs, firestorm_steps, world_steps, touch_controls): additive only, nothing removed, each change behind its own `W146*_OLD` switch. All runs headless under `flock /tmp/w137_godot.lock`.

| Test | New code | Old code (switch) |
|---|---|---|
| `test_w146_landed.gd` | PASS | FAIL L1 (`W146L_OLD=1`) |
| `test_w146_boss_soft.gd` | PASS (smelter -39 % / -41 %, colossus -45 % / -46 % in two runs, both standing) | see below (`W146B_OLD=1`) |
| `test_w146_firestorm_hurl.gd` | PASS | FAIL U1..U5 (`W146F_OLD=1`) |
| `test_w146_vehicle_hud.gd` | PASS 26 of 26 | FAIL V2, V4 for gunship and tank (`W146V_OLD=1`) |
| `test_w146_more_jobs.gd` (direct, 900 s) | PASS J1..J9: HIJACK 347 m, pays 500; HELI RESCUE 4 of 4 steps, 3 landings, pays 1429; FIRESTORM 3 of 3 steps, pays 740; 0 fails, 0 deaths | FAIL J7 (`W146F_OLD=1 J_PARTS=fire`) |

Found and fixed: the colossus check S2 did NOT fail reliably on the old code. One old-code run lost 34 % (every pass hit, 60 of 61) against the 33 % bar, so S2 passed; only S1 failed. A second old run gave 26 %. Added S5 to `test_w146_boss_soft.gd`: 60 rounds of 40 fed straight into the smelter plate and the colossus hull, no aim and no clock. New: the smelter overheats and the hull lets through at least x1.4 of the sealed rule. Old: 0 overheats and exactly the sealed 1080, so S5 fails every time. No bar lowered, no check removed. Commit 01b3c5b4.

Not re-run by the checker: the perf gate, the rendered frames, and the regression list (the checker changed one test file only, no game code). The builder's LOW total draws are 96 of 100, one above the 95 baseline quoted in the task, under the limit.
