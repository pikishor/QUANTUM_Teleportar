# w135-integrator progress
GOAL: integrate wave 135 (enemies, vehicles, polish, critic): import, full suite, perf, visual QA, touch reruns, HANDOFF, commit, push.
Base: HEAD 44f1575e. Scratch: /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad (suite135/, head135/)
- started; next: import, full suite in background (suite135/run_suite.sh, results suite135/results.txt)
- renamed polish vegetation switch W135V_OLD -> W135G_OLD (collided with w135-vehicles): vegetation_world.gd:41, test_popin_turns doc, HANDOFF, polish log. To verify: W135G_OLD=1 test_popin_turns FAILs
- import OK (no errors); suite135 running (bg, 390 files, ~2 h); HEAD copy at scratchpad head135/godot (imported)
- suite 190/390: 189 PASS, FLAKY interior_gameplay (known flaky in w134 CI)
- suite 272: FAIL popin_forest_w134_b (MED fly 234 pops run1, drive 2 run2), FLAKY popin_forest_w134 (LOW drive 32), railways_ships, real_fight, reach_w120. Plan: quiet compare new vs HEAD after suite
- suite DONE 390: 381 PASS, 8 FLAKY (interior_gameplay, popin_forest_w134, railways_ships, real_fight, reach_w120, shotgun_ttk_w135, soak_quick, tankmis_w129), 1 FAIL popin_forest_w134_b. integration + full_quick PASS. Next: new vs HEAD compare of popin_forest
- REAL REGRESSION: popin_forest_w134_b under 3-parallel load: new FAIL 2/2 (fly 194 pops, refill lag 3 s, 12k pieces), HEAD PASS 2/2. Cause: polish fan + accel prefetch also in the air. Fix: VegetationWorld._on_ground (eye_alt<4) gates both; W135F_OLD=1 = old. Testing.
- fix v3: fan bounded (FAN_REACH 48 m), ground only, sector distance per piece; 3-parallel w134_b: PASS, PASS, FAIL(1 fern pop) vs before fix FAIL 2/2 (194 pops) and 3/3 (157-343 drive pops after v1). Next: popin_turns new + W135G_OLD, popin_forest_w134
- popin_turns_w135 new PASS 0/0, W135G_OLD FAIL 25/66; popin_forest_w134 LOW PASS; tankmis 2 new + 1 HEAD PASS (flake). Next: perf run 1 (bg, scratchpad perf135.log)
- perf run 1: LOW 71/92 death 106 OK; MED 93/124 prims 242k death 141 OK; HIGH 106/141 death 157 OK; AIR L/M/H PASS (worst LOW tank9 107, MED heli 134). EXIT 0. Next visual_qa
- visual_qa 27/27 PASS, latest.png looked at (normal). Next: final touch reruns (2 jobs, scratchpad final135/)
- final reruns 16/16 PASS; HANDOFF section written. Next: commit + push
- DONE: commit 4739ede6 pushed to origin/main (this line left uncommitted)
