# w136-critic progress log
GOAL: independent finger-only review of wave 136 (world look + leftovers) at phone aspect LOW/MED, write docs/sprint/review_w136.md, fix what is found (each with a failing-on-old check).
DONE:
- started 2026-12-02 08:00; read ROUND7, PLAN, ROUND6 rules, HANDOFF w135/w136 sections, review_w135.md.
- tests/dev_w136_critic.gd written (extends dev_w135_critic; phases walk, drive, fly, bank, slope, map, skiff + foes/veh/stairs). Runner: scratchpad cr/run.sh Q PHASES TAG (xvfb, mobile renderer, 1200x540).
- FOUND 1: HIGHLINE RIVER head (points 2-10, x~800 z~-2600) floats up to 24 m over the HIGH TARN bowl: the lake carve (min) digs under the river channel; ribbon of water in the air (old and new; w136 bank widening made it wider). surface_at says water 21 m above the ground there.
- FIX 1 done: WaterLayout.carve keeps a river's bed/banks out of a lake bowl (outside the lake disc), WorldLookW136.bank_widths: no bank found -> base width, no pad over a crest. Switch W136CR_OLD=1. Check tests/test_critic_w136.gd: new PASS 3/3, old FAIL 3/3.
- FOUND (not fixed): NORTH CREEK runs at 2.8 m into a 45 m slot canyon under the HIGHLINE (an aqueduct look at 100,-1800); stepped floating pool slabs below the EASTWATER fall (1991,57).
- Related tests PASS after fix 1: world_look_w136, water_world, terrain_world, reach_w120, landscape_dressing.
- First LOW full run OOM-killed (7.3 GB RSS, lavapipe) after the 18.3 h city flight; MED single run too slow -> now scratchpad cr/all.sh runs groups drive,map | fly | bank,slope,skiff | foes | veh,stairs per tier in fresh processes (log cr/all_done.txt).
- LOW seen so far: city air fine (skyline one height), river from 150 m B, storm drake at the mountain lair = big flat blue blocky shape (C, AlienKit not rebuilt).
NEXT:
- study dev_w135_critic.gd probe, bot_world_audit_w136.gd; build tests/dev_w136_critic.gd
- render LOW + MED phases; look at frames; grade; fix
DECISIONS:
- switch W136CR_OLD=1 = every critic fix off (planned)
TESTS AND PERF:
OPEN PROBLEMS:
