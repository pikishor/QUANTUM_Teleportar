# w134-buildings progress log
GOAL: owner round 8 item 4: enterable buildings are real multi-floor buildings (stairs, rooms, roof, combat, climbing); finger-only test tests/test_buildings_w134.gd.
ROOT CAUSE (census probe tests/dev_w134_census.gd): every lot has a glowing USE door (city_doors.gd) that teleports to ONE room at InteriorGameplay.ORIGIN.
  947 walk-in towers (TowerFloors, block lots >= 12 m) keep that USE door on their OTHER street face; 1124 other lots (offset/stepped/podium/tiered/landmark) are USE-only.
  So the glowing door the owner walks to nearly always gives one room.
PLAN (switch W134_OLD=1 = all off, TowerFloors.w134)
 1 walk-in lots: the USE door becomes the walk-in street door (marker moved, no USE prompt, doors_of/map skip it).
 2 setback classes (offset/stepped/tiered/landmark/podium) on core blocks: walk-in through part 0 (floors on its facade lines, terrace roof at part 0 top), only part 0 collider off; stair house must clear upper parts.
 3 kinds warehouse (door type warehouse/cargo_bay) and shopflat (house lots with a business door type): shop / hall ground floor.
 4 foes on a hashed floor (any floor), loot pickups per floor; ladder (Traversal zone) from terrace up to the top roof of setback buildings.
 5 tests/test_buildings_w134.gd (fingers), frames per floor + roof.
DONE
- read docs, census probe.
NEXT
- implement 1..4 in scripts/interiors/tower_floors.gd (+ interior_gameplay nearest_door/doors_of, map_screen, city.gd is_inside_building/ground_height).
DECISIONS
TESTS AND PERF
OPEN PROBLEMS
- 19:50 implemented in scripts/interiors/tower_floors.gd: w134 switch, setback collect (part 0 base, terrace top, stair house corner search over 2 faces x 2 corners),
  _claim_doors (USE door -> walk-in door, keys pos0/n0/name0/tower/walk_in), kinds warehouse + shopflat (_hall, _shop), foe_floor_of + _spawn_foes, _loot, ladders
  (_add_ladders, Traversal zones, _ladder_mesh), set_w134(on) for tests; city.gd (is_inside_building / ground_height above open_top), interior_gameplay (nearest_door,
  doors_of, markers, rumours skip tower doors; redo_markers), campaign_runner _find_door, map_screen skip, street_detail collects towers first, tower_lift shaft top.
- census: 947 block + 14 offset walk-ins now; setback: 1012 outer (streamed colliders, kept USE), 66 upper part over the stair house corner, 59 shops, 11 too low.
- 20:30 traversal.gd: ladder_down (walk into a ladder top from a roof climbs down; W134_OLD=1 off); roof_parapets.gd gap at TowerFloors._zones tops.
- tests/test_buildings_w134.gd (14 checks, 844x390, fingers): NEW PASS (about 60 s); W134_OLD=1 FAIL 11 of 13 (before the ladder-down check was added).
NEXT: frames (bot), run related tests (floors_w121, lifts_w121, critic_w121, interior_seal_w133, interior_gameplay*, doors_w122c, rooms_w122, shops_w122, integration), perf at end.
- 20:55 frames looked at (tests/bot_w134_buildings.gd, 1200x540 LOW): street, shop floor (counter, shelves, people), floors 1-4 (corridor + room doors, people, armed man),
  stairwell, terrace + stair house ladder, ladder on the upper part, upper roof view, tower glowing door = walk-in doorway, warehouse floor 1 (racks). OK.
NEXT: related tests, then perf.
- 21:20 related run 1: PASS critic_w121, lifts_w121, interior_seal_w133, interior_gameplay_missions/_vendors, doors_w122c, touch_buttons_r7, shops_w122, npc_dialogue2,
  play_critic_w113, render_glitches, traversal, campaign_runner, critic_w116. Fixed after it: floors_w121 picked a setback building (nearest() now skips setback unless asked);
  rooms_w122 wanted the wave 122 top-floor group (kept, the w134 floor group comes on top); interior_gameplay's weapons door was a walk-in shop (doors_of skips walk-in doors).
  hud_camera_final hit a half-saved file (race), integration / mission_board timed out under 3 jobs: rerun.
- 21:45 walker_blocks (tower_floors.gd): enemies' steps (drone.gd) and their bolts (enemy_manager.gd) stop at the stairwell/lift block and solid room walls / furniture
  (a foe hid in the stairwell wall in a fight run). test_buildings_w134: NEW PASS 14/14 (3 runs), W134_OLD=1 FAIL 12 of 14 (the 2 left: setup + "never under a floor").
- reruns PASS: interior_gameplay, rooms_w122, hud_camera_final, floors_w121, mission_board, controls_w118. integration rerun solo pending.
DECISIONS: TowerFloors.w134 / set_w134(on), top_of(tw), open_top, foe_floor_of(tw), walker_blocks(p), nearest(.., setback=false), upper_rects(tw); door keys tower/pos0/n0/name0;
  Traversal.ladder_down; InteriorGameplay.redo_markers().
- 21:55 test_integration times out at 120 s here both with and without W134_OLD=1 (19 ok lines each, same load: another agent's render bot running): load, not this change.
  Its node line: 3142 nodes (limit 7000). Perf gate run 1 started.
- 22:20 street_detail.gd: a moved tower door's old USE spot keeps its storefront (sign, awning, windows, a lit display instead of the door frame); nothing drawn within
  3.4 m of the walk-in door. Frames 15/16 looked at. Perf run 1: LOW OK (draws 71, death 109); MED and HIGH NO_RESULT (bots did not finish: machine loaded, memory kills
  from another agent). Perf run 2 (last allowed) started.
- 23:40 perf run 2 (last): LOW OK draws 71 death 109; MED OK draws 93 death 140 prims 241.7k (death 264k); HIGH NO_RESULT (Godot OOM-killed at 4.5 GB in the shared
  memory cgroup, dmesg; run 1 the same). AIRFIELD LOW: heli 122 and flight 121 over (heli was 113-122 in wave 133 with every switch off); AIR MED/HIGH did not finish
  (the gate hit its 1 h limit). Integrator: rerun HIGH and the airfield gate on a quiet machine.
- final reruns: test_buildings_w134 PASS, test_interior_seal_w133 PASS.
OPEN PROBLEMS: 66 core setback lots (upper part over the stair-house corner), 1012 outer-district lots (streamed colliders) and podiums/low bases keep the USE room
  (one room); walls of rooms block enemies/bolts only on floors built round the hero; ladder over a facade window (cosmetic); test_integration times out (120 s) under load
  with and without W134_OLD=1.
