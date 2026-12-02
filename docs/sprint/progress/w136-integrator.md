# w136-integrator progress
GOAL: integrate wave 136 (world, leftovers, critic): import, full suite, perf, visual QA, touch reruns, HANDOFF, commit, push.
Base: HEAD e77f7946. Scratch: /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/suite136 (run_suite.sh, results.txt, logs/)
Do NOT commit: docs/sprint/progress/auto_*.md, AUTO_INDEX.md, docs/sprint/audit_w137/ (another agent's).
- started; next: import, full suite in background
- import OK; suite136 running (bg, 396 files); HEAD copy scratchpad/head136/godot imported (suite136/headrun.sh runs tests there)
- combat_feel timeout: also on HEAD (old flake). creature_kit: stale old-kit identity checks (w136 replaced rover/skiff/EM bodies) - to update
- test_airfield_w129 FAIL (new 5/6, HEAD 2/2 PASS): the PLANES tap press arrived 2-3 physics ticks late (input buffer flushed once per engine frame); fixed the TEST _tap_at/_tap to wait whole engine frames like test_touch_buttons_r7._tap; 3/3 PASS at load 9
- test_anim_w128 "ENTER boards SPARROW" (new 2/2 in suite): same late-tap cause; _tap waits engine frames; 3/3 boarding OK. Feet drift / hand-back still flaky (also on HEAD)
- test_creature_kit: rover/skiff/EM identity checks branch on VehicleSpecs.w136_on / EmLookW136.body_for (old checks verbatim with W136V_OLD/W136E_OLD); far body <= 2400 (Cars v2 class), near <= 10000. new PASS, old PASS
- test_enemy_types "exactly ONE mesh": brute now its own em136 body (2 meshes < operative 3); branch + new check "brute told apart by its own em136 body"; old PASS
- REAL REGRESSION test_critic_w121 cam (stairwell lens <1 m shows opaque hero): w136 crane fade cut TOWER_FADE_MORE to 0. camera_rig: CRANE_FADE_FLOOR 0.3 (W136I_OLD=1 = as left). new PASS, W136I_OLD FAIL; test_stairwell_w136 PASS 0 hidden
- test_device_fixes "wall shortens arm": hero drifted to z 5.29 before the check under load (wall 0.6 m thin in z); quiet: new + HEAD PASS. Recheck after suite.
- to recheck quietly after suite: combat_feel, critic_w134, director_round2_b, device_fixes (HEAD timed out under load too)
- test_release_prep: 6 new w136 car ORM/emit .import had size_limit=0 -> 1024 (images are 1024 already). Recheck after reimport.
- test_rooms_w122 'stairwell camera faded the hero' (new 2/2): the w136 crane lifts the lens so no fade; test now repeats the swipes with W136S_OLD set at runtime when the crane faded nobody, keeping the gun check. Recheck.
- suite DONE 396: 354 PASS, 20 FLAKY, 22 FAIL (many timeouts; my side runs overloaded it). Rerun of the 22 with 2 jobs -> suite136/rr1.txt
- rerun of 22 FAILs (2 jobs): 18 PASS (all fixes confirmed: release_prep, rooms_w122, airfield, creature_kit, enemy_types, critic_w121, anim_w128...). planes_w126_b + popin_forest_w134_b PASS on a 2nd run (flaky). test_integration + test_full_quick time out ALONE on new AND on HEAD at the same point (environment speed, not this wave)
- next: perf gate run 1 (bg, suite136/perf1.log)
- perf run 1 (final code): LOW 78/100 139k death 111 OK; MED 99/131 278k death 147 OK; HIGH 116/153 391k death 169 OK; AIR L/M/H PASS (worst LOW tank9 107, MED heli 134, HIGH heli 139). Next visual_qa
- visual_qa 27/27 PASS, latest.png looked at (normal). Next: final reruns (2 jobs, suite136/final.txt)
- final reruns 16/16 PASS; HANDOFF section written. Next: commit + push
- DONE: commit 98e468d9 pushed to origin/main (this line left uncommitted); HEAD copy deleted
