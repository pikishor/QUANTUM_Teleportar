# w147-missions progress (score_w146 gap 3: Missions 7, Vehicles 7)

Branch `worktree-wf_46cede75-6f5-3`, based on origin/main 02857b3d. Nothing removed or changed in the city, map, job recipes or old tests.

## Work items
| # | Item | State |
|---|---|---|
| 1 | Story chapter 2 (BORROWED WHEELS) from its card to its outro by finger (`test_w147_chapter2.gd`) | DONE. No game bug found: the wave 146 miss was the hour's driver |
| 2 | Driving jobs get their own verb or road piece (`scripts/missions/job_twists.gd`): DELIVERY quantum gates, HIJACK respray bay, CHASE pit ram, CONVOY pit ram + core chain, DESTROY VEHICLE quantum charge (moved 9 m to 6 m ahead: at 9 m the slow car could be shot before it reached it) | DONE, `test_w147_jobs_drive.gd` T checks; `W147M_OLD=1` is the fail-first |
| 3 | Foot jobs get their own verb (walk onto it with the stick): KILL PATROL volatile core strike, HACK two relays, DEFEND pulse pylon, ARENA surge leap and slam, BOUNTY scan uplink, BOSS-LITE armour siphon | `test_w147_jobs_verbs.gd` (same fail-first) |
| 4 | Job kinds played by finger to the result card | car: courier, hijack, chase, convoy, vehicle; foot: patrol, hack, defend, arena, bounty, boss (`test_w147_jobs_foot.gd`); FIRESTORM (`test_w146_more_jobs.gd`). Air: AIR RACE, HELI EXTRACTION (`test_w147_jobs_air.gd`), HELI RESCUE (w146) |
| 5 | HANDOFF w146 open item: helicopter set down in a static box does not climb | REAL, reproduced on the real layout, FIXED (`vehicle_craft.gd` `_move_air`, `W147H_OLD=1`; `test_w147_heli_in_box.gd`: old 0.0 m from 2 of 3 boxes, new 27 to 33 m) |

Test-driver fix: the job player handed a foot step over every 8 s, which reset its stuck handling (KILL PATROL once circled a wall for 240 s); a job with no step at the wheel is now one call.

Not played by finger: rescue, escort, heist, stealth, demolition (they also have no new verb).

## Final checks
- All six w147 tests PASS (drive, foot, air, chapter 2, heli in box, verbs); `W147M_OLD=1` fails the verb checks.
- Existing tests PASS: mission_board, mission_audit_kinds, missions_w137, world_missions, world_missions_air, w143_missions_audio, w145_mission_touch, w146_more_jobs, w146_landed, helis_w125, helis_w125_b, vehicle_roster.
- Perf gate `PERF_CHECK=1 tools/perf_report.sh 0 1 2`: exit 0. LOW 98 total draws in that run (94 and 97 in reruns; 94 with the twists node swapped out and also 94 with it in and a debug print), MED 273.6k triangles, HIGH 143 draws.
- Frames: `w147-missions/driving_jobs.jpg` (courier, hijack, vehicle), `air_jobs.jpg` (air race, heli extraction), `foot_verbs.jpg` (the six foot verbs).
- Not framed: chase and convoy (headless only); the quantum gates, respray bay and pit ram are not clearly visible in the driving frames. The air jobs got no new verb.
- Full suite (tools/test_all.sh) not run.

## Checker (wave 147)
- Defect found and FIXED: a foot job whose place was reached at the wheel never got its device (it was placed only if the step began on foot). `job_twists.gd` now puts it down when he steps out. `test_w147_verbs_by_car.gd` (hack, boss, defend): PASS; 3 of 13 checks fail with the old behaviour (`W147C_OLD=1`).
- Added the missing `test_w147_jobs_verbs.gd.uid`.
- Rerun to the end under flock, all PASS: heli_in_box, jobs_verbs, jobs_drive, jobs_foot, jobs_air, chapter2, and mission_board, mission_audit_kinds, missions_w137, world_missions, w145_mission_touch, w146_landed, helis_w125.
- Fail on the old code: heli_in_box (`W147H_OLD=1`: 0.0 m from 2 of 3 boxes), jobs_verbs (`W147M_OLD=1`: 12 of 13), jobs_drive (7 of 16; all five T checks, and chase and convoy are not finished without the pit ram).
- Do NOT have a fail-first: chapter2, jobs_foot, jobs_air. They are proof of play only, no game bug was behind them.
- Limits of the proof: the finger plays DELIVERY (courier) and DESTROY VEHICLE on foot (0 m driven), so only hijack, chase and convoy are driven. The defend frame in `foot_verbs.jpg` ("PULSE! 0 HIT") was taken before the pylon learned to keep its charge; the test now shows 188 hp off the Vael.
- Perf gate 0 1 2: LOW 98/100 total draws and 149.4k triangles, MED 125 draws and 273.6k, HIGH 143 draws; all verdict OK.
