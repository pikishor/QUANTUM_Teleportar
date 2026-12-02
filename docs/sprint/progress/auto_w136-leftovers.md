# w136-leftovers (done)

agent id a61128fd8ba557d71, 869 events, first activity 2026-12-02T03:57:05.843Z, last activity 2026-12-02T08:00:42.844Z

## Final report

w136-leftovers report. No commits or pushes. FIXED (each check fails on the old code): - (d) Floor 1 stairwell. A camera crane now lifts the lens over the hero's head in a walk-in tower, and the tower fade is eased. Stair walls are painted block and the steps concrete (new shader classes). Check: tests/test_stairwell_w136.gd (finger swipes) PASS, 0 hidden views of 40; W136S_OLD=1 FAIL. - (b)(c) Eleven EnemyManager monsters and bosses each have their own skinned Blender body (em136_*.glb) with clips driven by the AI. The shield bearer has a real curved shield node, and the mountain titan is now faceted stone. Check: tests/test_enemy_look_w136.gd PASS. It covers triangles, LODs, materials, clips, muzzle, six distinct boss silhouettes (IoU 0.21-0.52), the shield, the titan, and a kill by a finger on FIRE that plays the dead clip. W136E_OLD=1 FAIL 44 of 72. The FIRE kill check failed once in three runs (timing). - (a) Rover and skiff remodelled (car_rover_w136 / car_skiff_w136, with LOD1). Also found and fixed: CraftLookW135 tiled every baked atlas triplanar, which smeared the paint. Check: tests/test_vehicle_look_w136.gd (stick walk, ENTER, GAS by finger; LOD1 at 60 m; own-UV paint) PASS; W136V_OLD=1 FAIL 10 of 14. - (e) The perf scene now has a roster group (hiveling, shield bearer, awake stalker; roster=3). Other related tests PASS: enemy_look_w135, enemy_roster2, vehicle_look_w135, lobby_cam_w135, buildings_w134. PERF (two runs used): - Run 2: LOW OK, 100 draws / 139,598 tris, death 112. HIGH OK, 153 / 391,763, death 169. MED OVER: 280,063 total triangles against 280,000 (63 over), death 147. AIR LOW and MED PASS; AIR HIGH stopped before it reported. - After run 2, LOD_BIAS went from 0.5 to 0.25. A side-by-side measurement showed about 1-2k fewer triangles per body. The perf gate has NOT been re-run since: it needs one more `PERF_CHECK=1 tools/perf_report.sh 0 1 2`. FOUND, NOT FIXED: sea leviathan (a glassy spiked dome with striped tentacles; bot_leviathan_w136.gd); AlienKit bodies and alien wildlife; the Cars v2 street LO shell; trains not audited. FILES (paths under godot/): - scripts: camera_rig.gd, tower_floors.gd, drone.gd, operative.gd, overseer.gd, verb_boss.gd, em_look_w136.gd (new), roster_look_w135.gd, roster_human.gd, vehicle_specs.gd, craft_look_w135.gd - shader: tower_floors.gdshader - tests: test_stairwell_w136.gd, test_enemy_look_w136.gd, test_vehicle_look_w136.gd, bot_leviathan_w136.gd (all new); bot_perf.gd - blender: species_w135.py; species_w136.py, model_foes_w136.py, model_car_rover_w136.py, model_car_skiff_w136.py (new) - assets: em136_*, r136_*, car_*_w136 glbs and textures. The new assets' .import files were patched. The 182 tracked .import files the patcher also changed were reverted. - docs: docs/HANDOFF.md, docs/sprint/progress/w136-leftovers.md, docs/sprint/review_w136/leftovers_*

## Last notes of the agent

- 04:38:13 Now the test.
- 04:42:08 Now write the rover script.
- 04:44:25 Now the skiff.
- 05:33:48 Meanwhile, building the review sheets (no Godot needed).
- 05:33:56 Now a short README for the sheets, the docstring fix and the progress log.
- 06:45:27 Now the second (final) perf run.

## Recent steps (last 40)

- 05:37:59 Rerun LOD measurement
- 05:48:10 Check concurrent processes
- 05:48:15 select:TaskStop
- 05:48:17 
- 05:48:20 Wait for perf report to finish
- 05:58:22 Wait for perf report end
- 06:08:22 Wait for perf report end
- 06:18:21 Check perf progress state
- 06:18:26 Wait for perf AIR HIGH
- 06:28:25 Measure roster body prims with LOD bias
- 06:37:56 Read tower_shield code
- 06:38:06 List LOD levels of roster meshes
- 06:38:21 Check LOD threshold per tier
- 06:38:29 Read rest of tower_shield
- 06:38:35 Lighten the shield and rebuild
- 06:38:42 Read attach_creature mesh loop
- 06:38:50 Add LOD bias and reimport
- 06:39:23 Run enemy tests
- 06:41:04 Rebuild shield with middle detail
- 06:41:37 Rerun enemy look tests
- 06:42:42 Run camera related tests
- 06:45:30 Final perf run on three tiers
- 06:45:33 Wait for LOW and MED results
- 06:49:14 Controlled per-body triangle measurement
- 06:58:58 Check perf state
- 06:59:03 Wait for perf to finish
- 07:08:57 Wait for perf to finish
- 07:18:51 Wait for perf to finish
- 07:28:45 Wait for perf to finish
- 07:38:38 
- 07:38:39 Make sure perf processes ended
- 07:38:47 Identify remaining Godot processes
- 07:38:51 Controlled per-body triangle measurement
- 07:38:54 Wait for measurement
- 07:48:58 Wait for measurement
- 07:58:49 Lower LOD bias and render close-ups
- 08:00:09 Compare bias 1 vs 0.25 close-ups
- 08:00:11 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/w136/b25.jpg
- 08:00:30 Write HANDOFF section and update progress
- 08:00:42 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- godot/tests/test_stairwell_w136.gd
- godot/scripts/player/camera_rig.gd
- godot/tools/blender/creaturekit/species_w136.py
- godot/scripts/enemies/em_look_w136.gd
- godot/tests/test_enemy_look_w136.gd
- godot/tools/blender/model_car_rover_w136.py
- godot/tools/blender/model_car_skiff_w136.py
- godot/tests/test_vehicle_look_w136.gd
- godot/tests/bot_leviathan_w136.gd
- docs/sprint/progress/w136-leftovers.md
