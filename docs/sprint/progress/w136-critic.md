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
- LOW all groups done (frames sheets docs/sprint/review_w136/critic_LOW_*.jpg, critic_tarn_before_after.jpg, critic_open_water.jpg). Engine memory flat (static ~570 MB, video ~270 MB): the 7-8 GB RSS is lavapipe, not a game leak.
- FIX 2 done: SeatPose._skiff136 (the w136 open skiff drove with empty seats; hero hidden, cls hover). Check tests/test_critic_w136_b.gd new PASS 10/10, old FAIL 2. test_vehicle_look_w136 PASS; test_anim_w128 feet-drift check flaky (h_scout / t_heavy, fails with W136CR_OLD=1 too, under load).
- NOTE: the river 'skiff' phase was my mistake: skiff is a hover car (cls hover), not a boat.
- 10:30 skiff rendered LOW (new): hero seated, head over the seat back (critic_skiff_after.jpg). MED drive/map and fly sheets copied (critic_MED_*.jpg). all2.sh running MED_bank, MED_foes, MED_veh.
- 11:10 MED all groups done (sheets critic_MED_ground/foes/veh_stairs.jpg); old skiff frame -> critic_skiff_before_after.jpg; perf_report run 1: LOW 78/100 139k death 112 OK, MED 99/131 278k death 147 OK, HIGH 116/153 391k death 168 OK (AIR cut by my shell timeout; air_perf.sh per tier: LOW PASS, MED/HIGH PASS). Final rerun test_critic_w136 + _b PASS. review_w136.md + HANDOFF section written.
NEXT:
- DONE. Final report sent.
DECISIONS:
- switch W136CR_OLD=1 = every critic fix off (planned)
TESTS AND PERF:
OPEN PROBLEMS:
