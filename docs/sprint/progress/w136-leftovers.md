GOAL: wave 135 leftovers (a) cars/skiff/rover/street LO shell + train audit, (b) cartoon monsters / AlienKit / wildlife rebuild, (c) five distinct bosses (titan, leviathan, shield bearer shield), (d) floor 1 stairwell grey wall + stair wall texture, (e) perf scene roster enemies.
DONE:
- (d) stairwell: CameraRig._stair_crane (short arm in a walk-in tower lifts the lens over the head, tips down; tower fade extra eased by crane), switch W136S_OLD=1 (CameraRig.stair_old, TowerFloors.stair_tex).
  Stair walls class 4 (painted block), steps/landings class 5 (concrete) in tower_floors.gd + assets/shaders/tower_floors.gdshader. Test godot/tests/test_stairwell_w136.gd: NEW PASS (0 hidden of 40 views), OLD FAIL 2 (5-8 hidden of 10, 0 stair-class verts).
- (b)(c) Blender: tools/blender/creaturekit/species_w136.py + tools/blender/model_foes_w136.py -> assets/models/foes/em136_{brute,stalker,walker,pouncer,mender,overseer,smelter,bulwark,hound,skimmer,phasewright}.glb,
  r136_shield_bearer.glb (real curved tower shield, own "Shield" node), r136_mountain_titan.glb (faceted strata). tower_shield() + new mountain_titan() live in species_w135.py (old under W136_OLD=1 at build time).
  Game: scripts/enemies/em_look_w136.gd (EmLookW136, switch W136E_OLD=1), hooks: drone._build_visual, operative (em_ap, _animate_clips, dead clip), overseer (no spikes), verb_boss (no platform), roster_look_w135.gltf_for (ROSTER).
  Test godot/tests/test_enemy_look_w136.gd: NEW PASS (boss silhouette IoU 0.21-0.52), OLD FAIL 44 of 72.
- (a) rover + skiff remodels: tools/blender/model_car_{rover,skiff}_w136.py -> assets/models/car_{rover,skiff}_w136.glb (+ Body_LOD1, 1K atlases), VehicleSpecs.W136_MODEL (switch W136V_OLD=1).
  Found: CraftLookW135.dress tiled EVERY textured craft surface triplanar (baked atlas islands smeared as rings): now skips materials with their own albedo + normal map (W136V_OLD gives the old).
  Test godot/tests/test_vehicle_look_w136.gd (finger stick walk, ENTER, GAS; LOD1 at 60 m; own-UV paint): NEW PASS, OLD FAIL 10 of 14. test_vehicle_look_w135 PASS.
  .import of the new glbs/textures patched by tools/blender/patch_imports.py; the 182 tracked .import files it also touched were reverted (git checkout) and reimported.
- (e) tests/bot_perf.gd: roster group (hiveling + shield_bearer via AlienWorld.spawn_group, an awake em stalker); PERF RESULT gains roster=N; PERF_NO_ROSTER=1 skips.
- leviathan look bot tests/bot_leviathan_w136.gd (frames at lair_deep).
- sheets: docs/sprint/review_w136/leftovers_*.jpg + leftovers_README.md.
- perf optimisation: tower shield 2052 -> 1140 tris (r136_shield_bearer, em136_bulwark rebuilt), EmLookW136.LOD_BIAS on em136 + r136 bodies (0.5, then 0.25).
NEXT:
- integrator: re-run PERF_CHECK=1 tools/perf_report.sh 0 1 2 (no run left here after LOD_BIAS 0.25).
DECISIONS:
- switches: W136S_OLD (stairwell), W136E_OLD (enemy bodies), W136V_OLD (rover/skiff + craft triplanar). EM body ids em136_<type>, roster r136_<species>.
TESTS AND PERF:
- PASS: stairwell_w136, enemy_look_w136, enemy_look_w135, enemy_roster2, vehicle_look_w136, vehicle_look_w135, lobby_cam_w135, buildings_w134.
- perf run 1 (bias 1): LOW OK 100/142k d112; MED OVER 282 121; HIGH OK 153/398k d169. run 2 (bias 0.5, light shield): LOW OK 100/139 598 d112; MED OVER 280 063 (63 over); HIGH OK 153/391 763 d169; AIR LOW/MED PASS.
OPEN PROBLEMS (found, not fixed):
- sea leviathan: reads as a glassy spiked dome + striped (some red/white) tentacles when surfaced; needs a remodel.
- AlienKit bodies and alien wildlife not rebuilt; Cars v2 street LO shell (one 426-tri MultiMesh shell for 244 instances) not remodelled (prims budget); trains not audited.
