# w135-integrator (done)

agent id afe8874099c265a34, 251 events, first activity 2026-12-01T20:56:20.127Z, last activity 2026-12-01T23:24:53.528Z

## Final report

4739ede6 I committed wave 135 and pushed it to origin/main. Main had not moved since 44f1575e, so no rebase was needed. The commit leaves out the auto_*.md logs, AUTO_INDEX.md and wave_runner.js. Fixed: 1. **Pop-in regression from this wave.** test_popin_forest_w134_b failed in the full suite: 194-234 trees popped in while flying low on MED, and a refill took 3 s. With 3 tests running at once, the new tree failed 2 of 2 and the HEAD copy passed 2 of 2. - Cause: the w135-polish turn fan and start prefetch also ran in the air. The fan reached up to 160 m and grew when a refill was slow, which made the next refill slower. Each plant also cost 4 extra distance checks. A refill took 3-4 times as long. - Fix in godot/scripts/terrain/vegetation_world.gd: the fan and prefetch work on the ground only, the fan reaches at most 48 m, and each plant gets one cheap check. W135F_OLD=1 turns the old version back on. - Proof, under the same 3-parallel load: PASS, PASS, and one run failed on 1 fern pop. Before the fix it failed 2 of 2; an earlier version of my fix failed 3 of 3 with 157-343 pops while driving. - test_popin_turns_w135 still gets 0/0 pops, and fails with the old switch on (25/66). test_popin_forest_w134 on LOW passes. 2. **Switch name clash.** w135-polish's vegetation switch had the same name as w135-vehicles' (W135V_OLD). It is now W135G_OLD; the docs are updated. Full suite (390 files, 3 jobs, clean data folder per test, one retry): - 381 PASS. - 8 FLAKY: interior_gameplay, popin_forest_w134, railways_ships, real_fight, reach_w120, shotgun_ttk_w135 (a time limit under load; passes quietly), soak_quick, tankmis_w129 (2 runs on the new tree and 1 on HEAD all pass). - 1 FAIL: the pop-in test, fixed above. - test_integration and test_full_quick passed this time. Perf (PERF_CHECK=1 tools/perf_report.sh 0 1 2, run once on the final code; no limit raised): | Tier | Draws (visible / total) | Prims | Death | Verdict | |---|---|---|---|---| | LOW | 71 / 92 | not noted | 106 | OK | | MED | 93 / 124 | 242k | 141 | OK | | HIGH | 106 / 141 | 380k | 157 | OK | AIR LOW, MED and HIGH all PASS (worst: LOW tank9 107 of 111, MED heli 134 of 151). - **Visual QA:** 27/27 PASS. I looked at docs/shots/latest.png and it looks normal. My pop-in fix is measured by the test only; I did not render frames of it. - **Touch tests on the final tree:** all 16 PASS (2 jobs): enemy_look, vehicle_look, shotgun_ttk, popin_turns, lobby_cam, air_city and _b, critic and _b, _c (all w135), touch_buttons_r7, popin_forest_w134 and _b, air_clear_w134 and _b, cars_v2. Found, not fixed: - The vegetation fan still adds some work on the ground under load (the 1 fern pop above). - Still poor-looking: the cartoon monsters, the AlienKit bodies and the alien wildlife; the five bosses share one model; mountain titan is blobby; sea leviathan was not seen in frames; the shield bearer's shield is a flat card. - Street cars at 15-42 m are one stretched sedan shell; the real cars, skiff and rover were ...

## Last notes of the agent

- 20:58:41 Now let me poll the suite.
- 20:58:54 Waiting for the suite monitor events.
- 21:24:11 All passing so far. Continuing to wait.
- 22:38:22 Main tiers OK; waiting for the air part.
- 23:10:48 Perf OK on all tiers. Now visual QA.
- 23:16:38 Meanwhile I'll draft the HANDOFF section.

## Recent steps (last 40)

- 22:13:51 Wait for runner completion
- 22:13:57 Compare popin_forest_w134_b new vs HEAD
- 22:16:22 3-parallel load compare new vs HEAD
- 22:18:52 Run with vegetation switch old under load
- 22:20:08 Compare refill stats
- 22:20:11 Show vegetation_world diff
- 22:20:35 Find eye_alt and flying test details
- 22:20:51 Restrict fan and start prefetch to ground
- 22:20:58 Rerun w134_b under load with fix
- 22:22:45 View _job_w134 start
- 22:22:58 Bound fan reach and cull per-instance fan math
- 22:23:05 Rerun w134_b under load with bounded fan
- 22:24:38 Replace 4 segment distances with a sector distance
- 22:24:42 Hoist fan angle out of inner loop
- 22:24:48 Rerun w134_b under load with sector math
- 22:26:13 Run turns test new and old, LOW forest
- 22:27:27 First-try failure reasons of flaky tests
- 22:27:31 Inspect promote slot freeing
- 22:27:33 View _free_slot
- 22:27:38 Compare tankmis new vs HEAD
- 22:28:27 Start perf gate in background
- 22:28:31 Wait for perf
- 22:38:25 Wait for perf completion
- 22:48:19 Wait for perf completion
- 22:58:13 Wait for perf completion
- 23:08:07 Wait for perf completion
- 23:10:50 Log perf, check visual_qa usage
- 23:10:53 Run visual QA
- 23:16:26 Downscale contact sheet
- 23:16:28 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/latest135.jpg
- 23:16:38 Start final touch reruns in background
- 23:16:39 Check HANDOFF end and THIRD_PARTY diff
- 23:16:42 Wait for final reruns
- 23:24:05 Check modified tracked files and disk
- 23:24:21 Write HANDOFF integration section
- 23:24:25 Stage wave files excluding auto logs
- 23:24:29 Commit and fetch origin
- 23:24:32 Push to origin main
- 23:24:37 Final log line and scratch cleanup
- 23:24:53 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
