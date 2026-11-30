# w133-popin progress log
GOAL: owner round 8 item 2 "things pop up while roaming": find every visible pop, fix (spawn out of view, LOD hysteresis/fades, stream ahead), permanent test tests/test_popin_w133.gd.
DONE
- (start 2026-11-29 19:35 UTC) read ROUND7, PLAN, ROUND6 rules, HANDOFF tail, OWNER_ROUND8.
- tests/popin_lib.gd: pop detector (every GeometryInstance3D: drawn state incl. visibility range, mesh swap; event when on screen, >=3px@540, not behind a solid ray).
  NOTE Mobile renderer: visibility_range_fade_mode FADE_SELF acts as DISABLED (hard cut, no hysteresis) -> range edges pop on the phone.
- tests/dev_w133_popin.gd: finger roaming probe (W133_MODES=walk,drive,low,high W133_Q=0|1 W133_SECS).
- probe needs .godot import (was missing after restart: ran tools/import.sh, 478 classes). Probe runner: scratchpad probe.sh (godot runner --timeout=800).
- BASELINE (LOW, 25 s each, pops/min on screen): walk city 94, drive 192 (mostly vehicle), fly_low city 67, fly_high city 48, country_walk 58, country_low 106, country_high 146.
CAUSES (LOW, old code):
- settlement_world: near chunks C*_*/Mesh appear at 190 m, Far vanishes at 149 m (FADE_SELF = hard cut on Mobile, 40 m overlap both drawn).
- terrain_world: Block_* LOD mesh swaps at 275-560 m, Chunk_* appear at ~620 m, chunks freed at ~390 m (26x), FarBlock appear/vanish.
- rail_world chunks appear at 650 m (range end, no fade), labels 280 m; outskirts_world Rails_* 520 m, site kits 1100 m; bridge_world 1450; alien_world 1200; fall_world ~1000 (code cull); anchor wires 1000; roam_marks 338; city Geometry 400 m.
- roof_parapets: coping strip appears at 14-15 m when the hero rises above 5 m / rebuild every 12 m (flying low over roofs).
- tower_floors TowerMesh/TowerGlass appear at 43-47 m; tower_lift CabinMesh at 39 m.
- vehicle: Body (full mesh) appears/vanishes at 4-11 m (near MultiMesh car <-> real car promote/demote), Beams toggle 12-17 m. OWNED BY w133-identity (cars change model), not touched here.
- fog: exp density 0.0052 city, x0.3 outskirts (weather.gd) -> far range ends ARE visible in the country.
FIXES DONE (switch W133P_OLD=1 = all old; PopFade = scripts/common/pop_fade.gd, preload, no class_name):
- assets/shaders/pop_fade.gdshaderinc (instance uniform pop_range, 4x4 Bayer complementary dither) + settlement.gdshader; settlement_world near/far cross-fade, rotors, chunks built earlier (br) + 2 s look-ahead.
- roof_parapets: StandardMaterial distance dither 24-36 m + 0.6 s dissolve in / out (meta pop_dither / pop_fade_in / pop_faded).
- tower_floors (TowerMesh meta pop_same, fade_in / fade_out_free by GeometryInstance3D.transparency), tower_lift (both modes).
- PopFade.distance_fade (Fader node, transparency over the last metres): outskirts kits/rotor/scorch/portal/rails, rail chunks/signals/labels, bridges, anchors, aliens site mesh, city cables.
- TERRAIN GEOMORPH: terrain_mesher morph targets (UV2 = next level / far heights, UV.x flag), terrain.gdshader vertex morph by Chebyshev distance from the hero (morph_c, morph_band LOD0 0.52-0.8 CHUNK, far (r1-1)CHUNK*0.76-0.96, sink 2.25), terrain_world (meta pop_morph), air_draws Block_ keeps meta.
- wildlife + aliens: no spawn in view (frustum + margin), wildlife no despawn while in view; aliens dissolve 155-190 m.
- popin_lib: fog weighting, transparency/dither/pop_range aware, skips markers.
- tests/test_popin_w133.gd DONE (79 s): PASS new (0 / 0 world pops a min city roofs / country; geomorph 0.000 m LOW+MED); W133P_OLD=1 FAIL 6 of 13 (42.9 / 114.5 pops a min, LOD0-LOD1 10.9 m, LOD1-far 25.8 m).
  Terrain mesher: with morph a cell on its parent's diagonal takes the parent's diagonal (_orient), else the morphed mesh is not the parent's surface (6.9 m).
- probe after fixes (LOW): fly_low city 1-3 / 25 s (vehicles), fly_high 0, country_walk 3-4 (far tile built after teleport), country_low 1 (vehicle), country_high 0.
- Frames: pop-event pairs (W133_SHOTS) at the settlement hand-over: before / after identical; strips old/new ctown LOW (scratchpad sheets) look the same, no shader breakage.
- Related tests (alone, low load): terrain_world, outskirts_settlements, outskirts_sites, floors_w121, lifts_w121, shops_w122, alien_world, fauna, animals_biomes, railways_ships PASS.
  Under load 12-18 (another agent's renders) several timed out; floors_w121 leak (+699 nodes) was REAL: PopFade._no_collide disabled the faded node's process -> tween never ran. Fixed (no process_mode change, tween TWEEN_PAUSE_PROCESS).
- PERF (PERF_CHECK=1 tools/perf_report.sh 0 1 2, once, load 5-17): LOW draws=69 total=90 death=104 OK; MED 113/135 death 150 OK; HIGH NO_RESULT (bot did not finish in my 3000 s cap);
  AIR LOW heli 118 FAIL under load -> rerun heli alone: new 109 vs W133P_OLD 108 (limit 111); MED staged new 113 = W133P_OLD 113 (the +18 vs wave 131 is not from this work).
- test_integration times out at the same point with and without W133P_OLD (not this work); 3181 nodes.
- HANDOFF section written.
NEXT
(done) report.
3. Fix causes, test_popin_w133.gd failing on old code (switch W133P_OLD=1).
DECISIONS
TESTS AND PERF
OPEN PROBLEMS
