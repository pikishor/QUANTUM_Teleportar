# w138-integrator progress
GOAL: merge w138 vehicles + store branches, full suite, perf, visual QA, squash, push.
Base: origin/main b05d08d9. Worktree .claude/worktrees/w138-integ.
- merged worktree-wf_a314ca64-e28-1 (vehicles) and -e28-2 (store): no conflicts
- full suite run 1 started (440 files, 3 jobs, clean XDG per attempt, 1 retry; whole run under flock)
- integrator fix: BULWARK reform radio line said "Wait for the next COLLAPSE." although shots now crack the shield (checker note): now "Shield is back. Shoot it down again, or COLLAPSE it." + Spanish; tests/test_w138_integration_radio.gd
- full suite run 1 (440 files): 426 PASS, 6 FLAKY (demo_menu, map_no_freeze, melee_gadgets, railways_ships, tankmis_w129_b, w119_critic), 8 FAIL (anim_w128, combat_feel, full_quick, integration, popin_forest_w134 + _b, real_fight: the w137 known load list; w138_vehicles_b)
- test_w138_vehicles_b #5 (both attempts: worst 47 / 54 of 40 hp in 2 s): traced with a stack print in Player.damage. The leviathan's own hits were capped at 40; the extra was a city event's strikers (EnemyManager._tick_bolts 7 hp, a BlastTable blast 19.5 hp) arriving during the 6 s. Not a creature: the test now rests the city event scheduler and the EnemyManager while it measures (check unchanged). 3/3 PASS alone; old code (W138C_OLD=1) still fails #5 (worst 65).
- test_w138_integration_radio: new code PASS; old story line FAILS 2 of 7.
- rerun of the 8 failures + neighbours one at a time started
- reruns one at a time: anim_w128, combat_feel, popin_forest_w134 + _b, real_fight, w138_vehicles_a, controls_w118, verb_bosses, localisation_complete PASS; full_quick + integration time out, same on base b05d08d9
- perf gate exit 0: LOW total 95/100 death 106; MED total 125, 278153/280000 tris, death 138; HIGH 143 / death 156; AIR all PASS
- visual_qa 27/27 PASS, latest.png looked at
- HANDOFF section written; squash + push next
