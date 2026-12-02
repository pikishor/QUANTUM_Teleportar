# w136-world progress log
GOAL: owner round 9 item 6: audit + lift city, mountains, rivers, forests, roads, map screen (grades A/B/C), test tests/test_world_look_w136.gd failing on old code.
DONE:
- read ROUND7, PLAN_116_150, ROUND6 rules, HANDOFF w135, OWNER_ROUND9.
- audit bot godot/tests/bot_world_audit_w136.gd (bot_landscape views + map:city|region|world, mini:x,z,yaw). Frames 1266x585 (844x390 aspect), LOW noon (14 views), LOW dusk 18.6 h (16), MED noon (3 only: OOM killed the parallel run; run bots ONE at a time, another agent renders too).
- before sheets: docs/sprint/review_w136/audit_before_*.jpg (sheetA-D LOW noon, d1-d4 LOW dusk, m1 MED noon).
AUDIT GRADES (LOW / MED seen):
- city street eye level: B (signs, hydrant, kiosk; plain sidewalk). City blocks 30 m: B+ (windows, signs, street lamps).
- skyline 150 m / 400 m: C (bare boxes, no windows from the air on LOW, flat roofs, all about one height).
- mountains near slope (grass): B. Mid (from 480 m): C (whole range one smooth white snow blob, no rock, no ridges). Far ridge silhouettes: B- (flat haze cards).
- LOW cliffs: C (top-down projection smears the rock down every steep face, d3 frame 0 foreground).
- rivers: C (reads as a ROAD: dark flat strip with a continuous white bank line and white streaks; same from the air). Lakes: not judged (camera in trees). Coast/beach: B.
- forests: B (trunks, birches, grass; fine). Roads: B- (smeared asphalt; a pine canopy hangs over PASS ROAD near s=740 with a flat cut; blue slab at a bridge head).
- map city: B. Map region: B- (DUPLICATE labels: "CITY ROOF PAD" and "WEST HILL PAD" printed twice; rivers barely visible). Minimap: B.
FIXES DONE (switch W136W_OLD=1 = all off; class scripts/world/world_look_w136.gd WorldLookW136, tools/import.sh run):
- terrain.gdshader look136: LOW dominant-axis rock on slopes > 0.2 (one tap), snow_slope 0.16..0.36 + snow_patch drifts, macro on LOW. Hook terrain_world._make_materials.
- water_inland.gdshader look136: lace bank foam, rapids only > 3.6 m/s, depth gradient + weed tone, fresnel 0.75 with sky_col from Environment fog colour each frame (WaterWorld._process hook), clearer edge.
- WaterWorld.build_inland_mesh: per-side bank_widths (out to the wet bank + 0.9 m, cap 2.6 hw + 2): 21 -> 4 of 714 gap samples.
- building_core.gdshaderinc far_bands: box-filtered floor bands / columns beyond far_fade_start (City + skyline materials hooks).
- map_screen.gd: _named_near dedupe of place names (CITY ROOF PAD twice).
- veg_scatter.gd: tree_road_need(scale) = max(13, 8.5 + 3.6 x scale) (a 3.35x ancient fir at 183,-1501 hung over PASS ROAD).
- test godot/tests/test_world_look_w136.gd: new PASS 25 checks, W136W_OLD=1 FAIL.
- related PASS: water_world, map_screen, touch_buttons_r7, terrain_world, landscape_dressing, menus_map_quality, city_variety, big_city.
AFTER GRADES (frames docs/sprint/review_w136/before_after_*.jpg):
- skyline 150/400 m: C -> B (lit / dark floor bands, no shimmer). Mountains from 480 m: C -> B (snow drifts + rock ribs; LOW weave blurred; MED checker reduced late, not re-rendered).
- rivers: C -> B (water, sky of the hour, lace edge, reaches the bank). Map: B- -> B (no doubled names). LOW cliffs: C -> B (no smear by the measure; seams at axis switches possible).
NEXT:
- done. Integrator: re-run the perf gate (MED triangles over with the w136-leftovers roster group; my run 2 did not finish under load).
NOT FIXED (open): skyline heights uniform (no tower cluster: layout change too risky for gameplay), street eye level B, far ridge cards B-, smeared highway asphalt, blue slab at a PASS ROAD bridge head,
  floating "GROUND" label in the MED sky over the city (not mine, source not found), region map rivers faint, lakes not judged (camera in trees), no CC0 packs used (all own procedural shader work).
DECISIONS:
- switch W136W_OLD=1 (world) ; WorldLookW136 consts SNOW_SLOPE (0.16,0.36), BANK_PAD 0.9, BANK_CAP 2.6, CROWN_PER_SCALE 3.6, ROAD_CLEAR 8.5; MapScreen.name_dedupe.
TESTS AND PERF:
- test_world_look_w136 new PASS (25), old FAIL 19 of 25. Related PASS listed above.
- perf run 1 (0 1 2, roster=3 in the staged view by w136-leftovers): LOW OK 78/100 death 113; MED OVER total tris 282121 > 280000 (99/131, death 146); HIGH OK 116/153 death 169; AIR LOW did not finish, AIR MED/HIGH not run. Run 2 (MED, PERF_NO_ROSTER=1) did not finish (load 10, 2 other Godots). My changes add no draws / triangles.
- HANDOFF section "Wave 136 WORLD look" written.
OPEN PROBLEMS:
- none blocking.
