# check:world (done)

agent id a89060f2a2d89ded1, 189 events, first activity 2026-12-03T15:38:37.668Z, last activity 2026-12-03T17:36:25.517Z

## Final report

Checker verdict, wave 137 "world": the builder's 14 fixes are real, but one had a gap that I fixed, and three of the six new checks failed on the new code in my first run. - Worktree: /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_5e8637df-835-5 - Branch: worktree-wf_5e8637df-835-5 - Final sha: 4c18fcd9 (on top of the builder's 1ba6a2d6; committed, not pushed, main untouched) - Progress doc: /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_5e8637df-835-5/docs/sprint/progress/w137-world.md (CHECKER section added) ## What I changed - **Finding 5, real gap, fixed:** a street race got no rival at all whenever the traffic was at its cap, which is the usual state of a busy street. The builder's own check showed "0 rival(s)" in 2 of my first 3 runs. `godot/scripts/world/city_event_actors.gd` now frees a slot for each rival and holds it from the moment it spawns. New check in `test_world_w137_b`, "with the traffic at its cap the race still has its 3 rivals", fails with `W137W_OLD=1`. - **`test_world_w137_c`, timing flake (1 of 3 runs):** the lightning flash was read a frame after the strike, and a slow frame outlasts the flash. It is now read in the strike's own frame, with the same thresholds. - **`test_towers_w137_b`, "FIRE held kills one" failed 1 of 4 runs:** I did not reproduce the cause. The loop now aims at the nearest man and counts only a dead man as a kill (it used to count a man who walked off the floor). 3 of 3 runs pass since; that is not proof the flake is gone. No check was removed or loosened, and no limit was touched. ## Test runs (all under `flock /tmp/w137_godot.lock`) - **New code:** `test_towers_w137_b`, `test_world_w137_b`, `test_world_w137_c` pass 3 of 3 after my changes; `test_events_w137`, `test_towers_w137`, `test_world_w137` passed once. - **Old code (`W137W_OLD=1`):** all six fail — 16/21, 6/14, 10/13, 8/18, 9/12, 6/12. - **Related, once each, all pass:** `test_city_events_live`, `test_city_events`, `test_weather_states`, `test_day_night`, `test_progress`, `test_quantum`, `test_quantum_teleport`, `test_buildings_w134`, `test_reach_w120`, `test_interior_gameplay_vendors`, `test_shops_w122`, `test_floors_w121`, `test_save_robustness`, `test_player_robustness`. - **Not run:** the full suite, the airfield perf views, and `test_interior_gameplay` (the flake the builder reported). ## Perf gate (measured; the builder had only reasoned) Staged view and 4-enemy death only, `PERF_AIR=0`. | Tier | Result | Numbers | |---|---|---| | MED | OK | 131 draws; 279,055 and 278,143 triangles of 280,000; death 146 / 147 of 150. Old code: 278,033. | | HIGH | OK (one run) | 153 draws, death 169 of 170 | | LOW | flips OK / OVER | total draws 100 to 103 of 100 across runs; death 111 to 113 of 115 | - **LOW is not caused by this wave.** With `W137W_OLD=1` and a clean user folder the same view gave 100 three times and 103 once. I did not find the cause; it needs the perf gate's owner. - **The wave does cost triangles.** A full mesh census, old ...

## Last notes of the agent

- 16:47:00 Meanwhile I write the checker section of the progress doc.

## Recent steps (last 40)

- 15:58:19 Inspect the failing new-code runs
- 15:58:39 Rerun the three failing tests twice
- 15:58:41 Read race build, exposure writers, lib timing
- 15:58:55 Read spawn_traffic and spawn_near
- 15:59:04 Read vehicle manager cap helpers
- 15:59:10 Read _free_slot
- 15:59:20 Wait for reruns
- 16:08:47 Apply race fix and test edits
- 16:09:03 Make strike read deterministic, tidy edits
- 16:09:14 Adjust fill position; look at fire loop helpers
- 16:09:21 View fire loop and look helper
- 16:09:37 Rewrite fire loop; run three tests 3x new plus old
- 16:09:49 Check perf gate prerequisites
- 16:09:55 Wait for test batch
- 16:19:41 Wait for the rest
- 16:27:19 Run related tests and the staged perf gate
- 16:27:26 Check chunk assign/release shape state
- 16:27:33 Wait for related tests and perf
- 16:37:17 Keep waiting for perf
- 16:47:15 Append checker section, wait for perf
- 16:48:23 Measure LOW perf with old switch and again new
- 16:51:14 Bisect the LOW draw regression by fix switch
- 16:57:04 Diff perf logs old vs new
- 16:57:13 Outline bot_perf
- 16:57:20 Read bot_perf setup
- 16:57:32 Temporary debug print in perf bot, run new and old
- 17:07:36 Stop broken run and fix debug print
- 17:07:41 select:TaskStop
- 17:07:42 Fix the debug print
- 17:07:43 
- 17:07:47 Run perf debug new and old
- 17:11:52 Inspect shared user dir state
- 17:12:00 Controlled A/B of LOW perf with a private empty user dir
- 17:18:10 Read census code
- 17:18:16 Census A/B of the staged view
- 17:23:20 Find visual effect of tower door claims
- 17:23:54 Full geometry census A/B in perf bot (temporary debug)
- 17:28:23 MED perf twice on new code and once old, clean user dir
- 17:36:03 Finish the progress doc and commit
- 17:36:25 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
