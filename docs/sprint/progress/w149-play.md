# w149-play: missions, combat, vehicles, controls

Branch `w149-play` from `7c939821` (Wave 148 merged, local main). Not pushed.

## Built (W149P_OLD=1 gives the Wave 148 behaviour for spectacle, squad, fuel tower, spire, landmarks, rocker)
- Kill and hit spectacle: `scripts/fx/spectacle.gd` (pooled shards and shock rings, body thrown).
- Squad play: `scripts/enemies/squad_tactics.gd` (SHIELD LINK, CALL DROP with a drop ship, boss PHASE DOME that only QUANTUM PULSE breaks).
- Demolition: `scripts/missions/fuel_tower.gd` (19 m tower, topples with chain blasts).
- Story chapter 3 set piece: `scripts/story/relay_spire.gd` (spire, giant eye, spire bolts, topple).
- Job landmarks: `scripts/missions/job_landmarks.gd` (stealth sight zones, hack dish, defend crystal, arena pylons, bounty spotlight).
- Vehicle weapon moments: NITRO SHOCK (car), main gun ground ring (tank), dogfight kill break-up.
- Controls: UP / DOWN drawn as one rocker in an aircraft (touch areas unchanged).
- Second session (after a restart): merged local main; driving jobs seen from far (a sky beam and road arrows on each quantum gate, the respray bay and the quantum charge; a turning arrow and ring over each car to ram, green at ram speed), `test_w149_road_marks`.

## Tests
- PASS headless: combat (44 s), demolition (33 s), chapter3 (60 s, all 3 steps by finger in 97 game s), dogfight (71 s, 2 of 2 bandits, 7 WARPs), jobs (39 s).
- `tests/test_w149_vehicles.gd`: NITRO SHOCK and tank ground ring by finger.
- Regressions PASS: w148_locks, w148_pulse, w148_warp, enemies, boss, combat_w137 a/b, stealth, stealth_missions, enemy_tactics, mission_board.
- `test_w146_vehicle_hud` V2 (tank): the PULSE disc (shown only while something is near) was gone after the drive push; old-toggle run queued.
- Perf LOW: total draws 98 / 100, prims 156,238 / 160,000, death 106 / 115; air views all ok.
- `tests/dev_w149_play.gd`: hand-run finger player for jobs never played by finger.

## Finger runs of the jobs not played before (headless, EASY, not god mode; `tests/dev_w149_play.gd`)
| Job | Result | Game s |
|---|---|---|
| BOSS-LITE | paid, result card | 44 |
| ARENA WAVE | paid, result card | 54 |
| BOUNTY | paid, result card | 37 |
| DESTROY VEHICLE (quantum charge) | paid, result card | 16 |
| HELI EXTRACTION | paid, result card | 136 |
| HELI RESCUE | `test_w146_more_jobs` J_PARTS=air: flown 4 of 4 steps, 3 landings, paid | 151 |
| FIRESTORM | paid, result card; also rendered LOW with frames (85 game s) | 49 |

The dev driver cannot fly HELI RESCUE (it times out); the w146 test is the proof for that job.

## Perf (PERF_CHECK=1, merged code; "off" = W149P_OLD=1 on the same merge)
| Tier | staged total draws / prims, on | off | 4-death draws, on / off |
|---|---|---|---|
| LOW (100 / 160k / 115) | 97 / 154,086 | 97 / 153,678 | 107 / 105 |
| MED (140 / 280k / 150) | 125 / 278,635 | 125 / 279,643 | 140 / 136 |
| HIGH (160 / 430k / 170) | 143 / 382,011 | not run | 155 / - |

Staged view: nothing spent, nothing freed (differences are run-to-run). Death spike: the shards and rings cost 2 (LOW) to 4 (MED) draws while they live. MED's 280k is nearly full WITHOUT this branch (279,643).
Air views PASS on LOW and MED; on HIGH 7 of 9 views measured and inside budget (the run was stopped by hand before the tank and flight views to free the lock).

## Not fixed / open
- Vehicle handling physics is unchanged; only the weapon moments and views are new.
- Road marks are only on the driving jobs' devices; the respray bay frame at close range was not taken with its beam.
- HELI RESCUE: the dev driver cannot fly it; proof is `test_w146_more_jobs` J_PARTS=air.

## Last runs (after merging main up to 57534189)
- PASS headless: w149 combat, demolition, chapter3, dogfight, road_marks, jobs, vehicles (W149P_OLD=1 fails R1, R2, R3); w146_vehicle_hud, w137_ui_rules, hud_declutter, w145_hud_declutter, w147_jobs_drive, w148_warp, w148_pulse, w148_locks, vehicle_weapons, tank_arms_w127, enemies, boss, mission_board, w146_boss_soft, stealth, w137_touch_layout, touch.
- Flaky: `test_w147_jobs_verbs` Dbounty1 (the uplink not used) failed 1 of 3 runs with this branch, passed 1 of 1 with W149P_OLD=1; cause not found. `test_w146_vehicle_hud` V2 (the contextual PULSE disc counted as folded) failed once in session one, passed twice since.
- The last merge brought docs, shots and test uids only after the regression run.

## Checker
Fixed or added on top of the builder's `86fe49fe`:
- Vehicle classes differ on screen (`scripts/vehicles/ride_character.gd`, `tests/test_w149_handling.gd`): the tank rolls over cars (pressed flat, they blow up behind it), street trees, news boxes and bins (a street tree used to stop it dead), the main gun shoves the hull back 1.5 m; helicopter nose -21 degrees under throttle and +11 in a flare (was -4 / -5); plane banks 72 degrees (was 45); a bus leans 4.2 degrees where a sports car leans 2.6 (was 2.9 / 2.9). Only the tank's part is physics; the rest is the model's attitude. Mission cars (`hold`, scripted) are never crushed.
- Chapter 3: from the hero's camera only the legs of the spire were seen. The eye opening (2.6 s) and the fall (4.3 s) are now wide shots from down the street; the hero cannot be hurt meanwhile and FIRE or JUMP ends them after 0.8 s. New check C6.
- Dogfight: D5 flies home by finger and is paid.
- `test_w149_combat` D1, D2 were labelled "old fails" but passed on the old code (the test armed the dome itself). It now uses the game's own `SquadTactics.arm_dome`, and both fail with W149P_OLD=1.
- `test_w149_jobs` M2 failed when rendered (slow frames closed the job); it now waits for the lamps.
- `test_w128_open` lamp check failed in 9 of 14 runs with this branch and in 2 of 7 with W149P_OLD=1: a street tree stood behind the lamp. After the tree fix it passed 4 of 4.

Fail on the old code (W149P_OLD=1): combat C1 C2 D1 D2 K1 L1 L1a L2, demolition T1-T4, jobs M1-M5, road marks R1-R4 R6, chapter3 C2 C4 C6, dogfight D2 D4, handling H1-H6, vehicles R1-R3.

Perf gate (PERF_AIR=0; LOW and MED on the final code, HIGH before the street tree change), total draws / prims / 4-death draws: LOW 97 / 153,554 / 107, MED 125 / 279,675 / 138, HIGH 143 / 383,007 / 155: all OK. MED has only about 325 of 280,000 triangles left; W149P_OLD=1 in the same session: 278,845.
Outside the gate's staged view the 100-draw LOW figure is passed: arena job 101, chapter 3 eye 106, dome 111, dome broken 159, fall 92-147; result cards 241-246. The same views on the old code were not measured.

Frames (looked at): `chk_handling_before_after_low`, `chk_chapter3_before_after_low` (before = the builder's version), `chk_combat_before_after_low`, `chk_combat_high`, `chk_demolition_high`.

Open:
- `test_w128_open`: in 3 of 18 runs with this branch the h_attack entry of the demo menu was not boarded (the hero stood at the harbour, 1360 m away); 0 of 7 with W149P_OLD=1. Cause not found. In 1 of 18 the van of the bridge check could not be spawned (script error, the check was skipped).
- `test_w147_jobs_verbs` Dbounty1: passed twice here, cause of the earlier failure not found; the test now prints a diagnosis.
- `test_stability_w137` passes but logs script errors ("carve"), with W149P_OLD=1 too.
- The drop ship call reads weakly in a still frame (a red beam in both versions); respray bay beam not photographed close up; HELI RESCUE proven only by `test_w146_more_jobs`.
