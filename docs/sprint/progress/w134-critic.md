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
- (02:20-02:27, found after restart) headless LOW forest+guns (c/fg_low.log): forest pops foot 0, car 19 (11 in rerun forest_dbg: 8 g_grass1, 1 g_bush2, 1 g_grass2, 1 g_poppy over 954 m, 40 s, bursts on turns at 25 m/s, refill lag up to 1.2 s), flight 0.
  guns: all 24 drop the trooper except m_axe (melee, 10 m away: bot does not walk in, not a bug). lobby camera probe: body visible at all 15 door points.
- (02:35 RESTART) a rendering LOW run was killed at b4 (55 frames in scratchpad c/frames). Next: render LOW forest,air,guns + MED all, then review doc.
- (03:05) rendered LOW forest,air,guns done (c/render_0_low_rest.log, frames c/frames/critic_LOW_*): rendered forest pops car 1129 / fly 13 (machine at a few fps: stress, headless 11/0 is the real number);
  FOUND D: city from 150/400 m by finger flight (camera behind, horizon view) is a milky haze, rooftops only as neon outlines (forest at 400 m reads). Probing fog values (added a fog note in _climb_to).
  guns: m_axe ALIVE = knockback 1.5 m pushes the frozen man out of reach 3.0 (bot artefact). g_twinbore needs 5 blasts / 5.2 s at 10 m (mag 2, pellets miss): weak feel, balance, not touched.
  lobby grey frames b0/b1/b4: camera pulled to 1.0 m at the stair door, hero faded by design (TOWER fade), wall fills screen: transient, not fixed.
- (03:45) review doc written (docs/sprint/review_w134.md), frames copied (critic_*.jpg). Perf gate run 1 started (c/perf_critic.txt). Next: rerun test_critic_w134 + _b after perf, report.
- (04:15) PERF_CHECK=1 perf_report.sh 0 1 2 (run 1 of 2): LOW draws=71 prims=138k death 110 OK; MED 93 / 243k death 141 OK; HIGH 106 / 326k death 158 OK; AIR LOW/MED/HIGH PASS.
  test_critic_w134 PASS, test_critic_w134_b PASS (final tree). Review doc docs/sprint/review_w134.md. DONE: report delivered. Not committed.
