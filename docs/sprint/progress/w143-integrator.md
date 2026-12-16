# Wave 143 integrator
Merged worktree-wf_93341b75-780-1/2/3 (prove-fix, missions-audio, visuals-world) clean onto origin/main 4cc42159.
- Suite (3 jobs, clean XDG_DATA_HOME, one retry): 458 pass, 5 flaky-pass, 4 first-pass fails. test_weapon_roster fixed at the cause (burning fields from 9 m+ quantum blasts leaked between cases; `_fresh()` now resets BlastOps). test_snake_combat and test_hunters_w130_c pass alone and 6/6 in parallel. test_anim_w128 fails identically on origin/main.
- Perf (PERF_CHECK=1 tools/perf_report.sh 0 1 2): LOW total draws 97/100, MED total triangles 279099/280000, HIGH 143 draws / 388628 prims; verdicts OK; AIR tiers 0, 1, 2 PASS (all three finished).
- Visual QA 27/27.
