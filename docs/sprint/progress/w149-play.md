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
