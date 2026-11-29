GOAL: integrate wave 131 (casual, testarea, critic): import, full suite, perf, visual_qa, touch reruns, HANDOFF, commit+push.
SCRATCH: /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad (suite131/res.txt; resumable: D=$S/suite131 bash $S/suite.sh; head131 = HEAD copy)
NEXT: import; full suite (bg); triage vs HEAD copy; perf gate; visual_qa; touch reruns; handoff; commit+push.
DONE:
- import OK; suite131 started 13:37; HEAD copy at scratchpad/head131/godot
- suite fails so far: airfield_perf_w129 (timeout), director_round5_b + energy_destructive_weapons (CARRIED wedge: tests moved, keep strict class-wedge check + new 11-disc check), full_quick + integration (timeouts, compare HEAD)
- suite done: 347 PASS/FLAKY(8), FAIL 8: airfield_perf_w129, full_quick, integration, real_fight, vehicle_overlap (timeouts/flaky? vs HEAD), director_round5_b + energy_destructive (CARRIED; tests moved), title_buttons (REAL: pause EXTRAS with ALL EXTRAS ran 5 rows off screen; fix Hud._more_fit, W131I_OLD; new tests/test_integ_w131.gd)
- FIX title_buttons/EXTRAS: Hud._more_fit; tests/test_integ_w131.gd (finger, main scene): W131I_OLD FAIL 2 (BACK at 766 off screen), new PASS; frames looked at (scratchpad/w131i/new|old)
