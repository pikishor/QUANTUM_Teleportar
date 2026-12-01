GOAL: independent review of wave 134 (buildings, forest pop, air haze, energy weapons + damage) by finger in the real main scene at LOW and MED; fix what I find with a check that fails on the old code.
DONE
- (start 2026-12-01 01:25) read ROUND7, ROUND6 rules, HANDOFF wave 133/134 sections.
NEXT
1. Write tests/dev_w134_critic.gd: finger roam (buildings x5, floors, roofs, fight upstairs, car at door; forest foot/car/air with veg_pop_lib; air 50/150/400 frames; 4 energy weapons + 20 guns).
2. Run LOW and MED, look at frames, write docs/sprint/review_w134.md.
3. Fix findings, each with a check failing on the old code (tests/test_critic_w134.gd, switch W134C_OLD=1).
4. Perf gate once at the end.
DECISIONS
- switch W134C_OLD=1 = every critic fix off. Frames to docs/sprint/review_w134/critic_*.jpg
TESTS AND PERF
OPEN PROBLEMS
- (02:05) tests/dev_w134_critic.gd (phases bld, lurk, track, forest, air, guns; C_Q, C_ONLY, C_SHOTS) + tests/dev_w134_critic_forest.gd (copy of forest_roam with SECS var).
- bld LOW at 1200x540: 5 buildings (offset hotel, office, apartment, hotel, warehouse): every floor + roof reached by stick; fight floor 2 ok; 5 cars at doors stop 1.05 m before the door line.
- FOUND A: armed men walk INTO the stairwell/lift block (Drone._step checks only the leading diagonal point, slips past a box corner) and stand in the lift's side wall (walker block ends 10.25, wall to 10.3): unshootable, their bolts die at once. 3 of 4 buildings in lurk (hero waits on the stairs 25 s).
- FOUND B: the w122 top-floor group spawns in the lift bay in narrow buildings (v = SHAFT_W+1.6+(iv-SHAFT_W-9)/2 < 2.95 when iv < 11.6).
- FOUND C: melee measured flat distance only: a KATANA on floor 2 killed men on floors 1 and 3; the EMBERFANG lunged at a man on the floor below (dashed 4 m, killed him through the slab).
- FIXED A+B+C (switch W134C_OLD=1 = TowerFloors.critic134 off): TowerFloors.walker_blocks(p, r) (body radius, lift block to end+0.2), Drone._step/_wblock (hook w134-critic), top group v clamp; PlayerWeapon.melee_reach_clear (LOS chest->centre/head) in _melee_swing, EnergyW134.tap_lunge (LOS + |dy| <= 1.8).
- CHECKS: tests/test_critic_w134.gd (men in block; new PASS 7/7, OLD FAIL 3: 1/128, 48/96, 32/128 looks), tests/test_critic_w134_b.gd (blade through floors; new PASS, OLD FAIL 3).
- (artefact, not a bug) at a 1280x1132 window GRAB sat on the stick spot: always use the phone aspect.
