# check:vehicles (done)

agent id aa1219ed4463dd45c, 175 events, first activity 2026-12-04T16:20:52.326Z, last activity 2026-12-04T17:53:52.324Z

## Final report

## Checker report: wave 138, vehicles The builder's six fixes hold up on the tests, and the perf gate exits 0. Two of the builder's claims needed correcting: "normal play hits this" for fault 1 is not shown, and the test_controls_w118 failures are not settled as a flake. - **Worktree:** /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_a314ca64-e28-1 - **Branch:** worktree-wf_a314ca64-e28-1 - **Commits:** afba3fc8 (builder), 95c79832 (checker, on top) - **Progress log:** /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_a314ca64-e28-1/docs/sprint/progress/w138-vehicles.md (checker section appended) ### What I confirmed (every run under `flock /tmp/w137_godot.lock`) - **New tests, new code:** `test_w138_vehicles_a` and `test_w138_vehicles_b` both pass. - **New tests, old code:** with the switches on, part A failed 7 of 15 checks and part B failed 6 of 14, all of them `[old fails]` checks. - **Perf gate:** `PERF_CHECK=1 tools/perf_report.sh 0 1 2` exits 0. LOW total draws are 94 of 100, MED triangles 278,153 of 280k, HIGH is OK, and the air views pass on all three tiers. No limit was raised. - **Regressions:** I re-ran five of the builder's 23: test_verb_bosses, test_campaign_runner, test_alien_world, test_w137_vehicles_a and test_w137_vehicles_b. All pass. - **NEW GAME:** the reset sits only in the fresh NEW GAME branch, not CONTINUE, chapter select or demo mode. ### What I changed - **Skiff on MED:** `godot/tests/test_w138_vehicles_a.gd` part #2 now runs on MED as well as LOW. The critic's MED fault was "not seated", and the builder's test only ran LOW. - New code: 18 of 18 checks pass. - Old code: 9 of 18 fail, and on MED the hero is not seated (ENTER label empty), which matches the critic's symptom. - No game code and no existing test was changed. ### Fault table | # | Fault | Status | Checker note | |---|---|---|---| | 1 | Third and later vehicles vanish; ENTER took a police car | FIXED for the state the test builds | The critic's vanishing was not reproduced; see below. | | 2 | Skiff sinks on LOW, will not seat on MED | FIXED | Now tested on both tiers. | | 3a | Tank and bike chase cameras blocked by buildings | FIXED | Tested with one block behind a tank only. The lens position jumps when a building enters the sight line; only the tilt is eased. | | 3b | LOW bike ends against a wall at 0 km/h | FIXED | | | 4 | Bulwark takes 0 damage | FIXED | The "boss bar on screen" check reads the data the HUD draws, not the drawn HUD. The radio line when the shield reforms still says "Wait for the next COLLAPSE." | | 5 | Big monsters deal 300-575 hp in seconds | FIXED | On the old code the leviathan's worst was 65 hp per 2 s in my run, against a cap of 40. | | 6 | NEW GAME keeps unlocked=3 and DEPOT open | FIXED | | ### Corrections to the builder's report **Fault 1, "normal play hits this": not shown.** - I ran the critic's own vehicle probe (`tests/dev_w135_critic.gd`, vehicle phase, sedan, sport, bike, tank, skiff, heli) headless on LOW and MED. - ...

## Last notes of the agent

- 16:59:25 My own edit had a parse error (I assumed `check` returned a bool). Fixing it and re-queuing.
- 17:49:53 Perf gate exits 0. Waiting on the five regression spot checks.

## Recent steps (last 40)

- 16:25:12 Run controls test 5 times each on old and new code
- 16:25:14 Read DemoMenu.spawn_vehicle and UseRouter
- 16:25:24 Read reach_query and vehicle phases of controls test
- 16:25:36 Check the hurt cap clock and callers
- 16:25:45 Read the NEW GAME path and its callers
- 16:25:50 Check start_new_game callers and new_campaign; poll runs
- 16:25:55 Check background run progress
- 16:26:04 Run the critic's vehicle probe on old and new code, LOW and MED
- 16:26:07 Review camera helpers and wedge rescue
- 16:26:13 Wait for controls runs and summarize
- 16:36:18 Summarize probe and controls results
- 16:36:31 Inspect failed controls run and plane flight test code
- 16:36:48 Poll runs and read perf script header
- 16:37:03 List probe env options
- 16:37:12 Find how the critic ran the probe
- 16:37:17 Inspect third new-code controls run
- 16:37:44 Add a MED skiff pass to test A
- 16:37:49 Check TestLib.check signature and poll
- 16:37:58 Check signature and wait for runs
- 16:41:42 Run controls test with temporary diagnostics, new vs vehicles-old
- 16:51:48 Compare car lists at the plane spawn
- 16:52:00 Queue test A rerun, more diagnostic controls runs and the perf gate
- 16:52:07 Check whether boss hints are translated
- 16:52:12 Read hint and damage shield branch
- 16:52:18 Wait and poll queue
- 16:59:22 Show compile error of my test edit
- 16:59:30 Fix helper and rerun test A on new and old code
- 17:02:42 Wait for perf gate and summarize
- 17:12:49 Summarize diagnostic runs, restore the controls test, peek at perf
- 17:12:57 Locate the old-code wrong-boarding run
- 17:13:06 Wait for perf gate result
- 17:23:04 Spot-check five regression tests and read perf result
- 17:33:00 Check what is running
- 17:33:05 Read perf result lines so far
- 17:33:11 Wait for perf and regression runs
- 17:43:05 Check perf and regression progress
- 17:43:11 Wait for perf gate exit
- 17:49:56 Wait for regression spot checks
- 17:53:34 Append checker section and commit
- 17:53:52 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
