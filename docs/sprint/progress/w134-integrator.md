# w134-integrator progress
GOAL: integrate wave 134 (buildings, world, weapons, critic): full suite, perf, visual QA, touch reruns, HANDOFF, commit, push.
Base: origin/main 7f7c0694. Scratch: /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad
- started; next: import, full suite in slices (scratchpad suite/).
- suite running (bg) scratchpad suite/run_suite.sh, results suite/results.txt; HEAD copy scratchpad head/
- test_blast_arsenal FAIL: expected hero blast mult lacked WeaponPowerW134.blast_k (x1.25 by design); test expectation updated, PASS new + W134W_OLD=1
- test_campaign_runner FAIL: Overseer hp expectation used enemy_hp_mult, spawn uses boss_hp_mult (x1.1 since w134); expectation now boss_hp_mult, PASS new + W134W_OLD=1
- test_critic_w123 FAIL (17 benches in front of doors): w134 walk-in doors moved into bench-set lanes. FIX tower_floors.gd _bench_blocks in _free_door_u (+ finer spots) and _claim_doors keeps the USE door when no clear spot (1 lot). PASS now; old FAIL 17. Probe tests/dev_w134_int_bench.gd (delete at end)
- test_enemy_roster2 FAIL x2 in suite (leap gate 5 surging); PASS alone current tree, W134W_OLD and HEAD copy: load flake, rerun at end. energy_weapons_w134 FLAKY (charged armour x2) - check
- test_interior_tasks_ui FAIL 3 (leave anywhere): w134 changed the nearest core checkpoint door -> room with 0 gates, bot left at entry in door reach (LEAVE button hidden). Same step-in as part 1 added; PASS. HEAD PASS. full_quick/integration: timeouts (old, as w133)
- test_open_world_freedom FAIL (ENTER at 0 of 5 doors): all 5 picked doors are w134 walk-in tower doors (no USE by design). Test now samples USE doors (not walk_in), + check most lots keep a USE door (1100/2130). PASS. Probe tests/dev_w134_int_doors.gd (delete at end). melee_gadgets FLAKY (decoy lands)
- test_player / _polish / test_progress FAIL: hardcoded carbine 14/30/9 -> PlayerWeapon.DAMAGE/_CRIT/_VEHICLE (17.5 by design). PASS new + W134W_OLD=1
- popin_forest_w134 FAIL x2 in suite (driving 8-9 grass pops = critic's open finding). WIP fix: vegetation_world.gd turn disk for grass/shrubs (W134I_OLD=1 off) + VegetationWorld.test_slow (test knob) + forest_roam only_drive/slow/weave + tests/test_popin_forest_w134_c.gd. First try under heavy load invalid (refill own work 6-13 s); retry after the suite.
- suite done 380: see scratchpad suite/results.txt
- vegetation turn-disk attempt REVERTED (made refills heavier, 57 vs 36 pops under emulated lag): left as open follow-up. Next: quiet reruns of load-flaky FAILs
- snake_blasts_w119: load flake, HEAD fails 1/3 under 3 parallel too; new 3/3 PASS. enemy_roster2 PASS quiet
- popin_forest_w134 (LOW drive) flaky on this box: quiet alone 1 pass / 2 fail (2-5 grass pops; start from rest with refill lag 1.5 s, and a sharp turn). Tried a grass/shrub turn disk (v x 2 lags, cap 14/26 m) with an emulated 1 s refill delay: 68 -> 20-25 low-layer pops, not 0, refills 2-3x heavier: REVERTED (no passing check). Open follow-up. energy_weapons_w134 2/2 PASS quiet.
- next: integration/full_quick timeout compare, perf, visual_qa, touch reruns
- integration + full_quick: time out on HEAD copy too (quiet; HEAD full_quick passed once, reached t=240 vs new t=220 in another run) old. Next perf run 1
- perf run 1 (final code): LOW 69/90 death 108 OK; MED 93/124 prims 242k death 140 OK; HIGH 106/141 death 158 OK; AIR LOW/MED/HIGH PASS (renderer mobile). EXIT 0. Next visual_qa
- visual_qa 27/27 PASS, latest.png looked at (normal). Next: final touch reruns (scratchpad final/)
- final reruns 12/13 PASS, interior_tasks_ui 1 flaky (officer walk) then 2 PASS. HANDOFF sections written. Next: commit + push
- committing (local main), then push
- DONE: commit 3c5de6db pushed to origin/main (log line left uncommitted after the commit)
