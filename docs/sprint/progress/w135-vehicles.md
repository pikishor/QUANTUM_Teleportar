# w135-vehicles progress log
GOAL: owner round 9 item 5: vehicles not "lego based": audit every vehicle class at phone aspect MED 4 m / 20 m, grade A/B/C, lift B/C, one model far/near/driven, test_vehicle_look_w135.gd.
DONE
- audit tool: godot/tests/vehicle_audit_w135.gd(.tscn) + godot/tools/vehicle_audit_w135.sh (every ROSTER kind at 4 m / 20 m, near=kind|hi|lo for the near cars). 13 s per 3 kinds.
- first audit (scratchpad): cv2 cars B (curved loft, glass, interior, wheels); near HI cars = re-proportioned sedan/box shell (shape differs from the real car);
  tanks t_* + classic tank/ltank/apc/artillery/aatank, quad, scooter, rover, skiff = C (flat-shaded boxes, flat vertex colour, purple/teal parts); aircraft B-/C (smooth hulls, flat paint, purple/teal wheels)
- NEAR EXACT KINDS: tools/blender/carv2/near.py build_kind_hi (LODS 7/8 = HI rings + roof keys) + build_cars_v2.py --near-kinds -> assets/models/cv2_near_kinds.glb (12 kinds, 694-1372 tris);
  assets/shaders/prop_nearcar_kind.gdshader. ONE HI node kept (test_art_library family cap 45: a node per kind was 57, reverted): NearTraffic.joined_kinds(mask) joins the kinds near
  (HI_KINDS 2/3/4 per tier, cached per set; UV2.y += 16*(kind+1), the shader collapses other kinds); _hi_allow / _hi_written limit the kinds; other kinds near fall to the far mesh.
- CRAFT LOOK: scripts/vehicles/craft_look_w135.gd (CraftLookW135, W135C_OLD=1 old): own-made tiling maps tools/textures/make_w135_craft.py -> assets/textures/craft_panel_normal/rough/camo/grime.png,
  triplanar object space; neutral fill glow; VehicleVisual.glow_k (0.25 on craft); armour matte + camo detail layer; hooks "w135-vehicles" in vehicle_visual.gd (build, set_paint, _apply_surface).
- BEVELS: VehicleCraftModels._prism_bevel / chamfered _cyl ends (bevel_on, BEVEL_MIN 0.06, bevel_min INF on TankModels instanced gear). Procedural tris 99.5k -> 144k summed over 76 models (max 3.9k).
- TankModels C_RUBBER for gear part bodies.
- BUG FIXED: ParkedCars.promote with a full VehicleManager returned null -> ENTER at a kerb car took another car (a sport 4 m away). Now frees a slot (W135_ROOM, off with W135V_OLD=1).
- TEST godot/tests/test_vehicle_look_w135.gd: new PASS 13/13; W135V_OLD=1 W135C_OLD=1: FAIL 10 of 13. identity_watch_w133.gd reads the kind MultiMeshes.
- military paints for armour (CraftLookW135.MILITARY; sci-fi kinds with a Glow node keep theirs); no grime on lacquered aircraft/bike paint.
- review sheets docs/sprint/review_w135/: near_handover_old_new_real.jpg (old HI | new | real, 12 kinds), before_after_4m/20m_{armour,air,small}.jpg (pairs before|after). (audit_before_*.jpg, before_after_1/2.jpg there are another agent's.)
- test_cars_v2: file-count expectation +1 for cv2_near_kinds.glb (check kept).
- HANDOFF section "Wave 135 VEHICLES" appended.
NEXT
- (done) for the integrator: full suite; open items below
GRADES (MED, 1200x540 phone aspect, 4 m / 20 m; tools/vehicle_audit_w135.sh; before -> after)
- Cars v2 real cars (compact sedan sport muscle suv van pickup bus taxi interceptor ambulance firetruck armoured luxury racer wagon truck delivery garbage hover): B -> B (loft, glass, cabin, lamps, flake+clearcoat; untouched this wave)
- Street / parked cars near the camera (HI, 12 kinds): C (another shape than the car you drive) -> A- (the kind's own archetype, same shape far/near/driven)
- Street cars 15-42 m (LO shell): B- -> B- (still one re-proportioned sedan shell: NOT fixed, draw budget)
- Tanks / armour (tank ltank apc artillery aatank + 20 t_*): C (sharp blocks, flat colour, teal/purple barrels and wheels) -> B- (chamfers, plate normal map, camo, matte, military paints, rubber gear)
- Helicopters (24) and aeroplanes (32): B-/C (purple/teal wheels and skids, flat paint) -> B (neutral parts, plate normal map, chamfered box parts, satin)
- Bikes / quad / scooter / hoverbike / qbike: C -> B- ; boat B- -> B- ; skiff, rover (old art): C -> C+ (normal map, no glow tint; shapes unchanged)
- Trains, air traffic: air traffic shares the aircraft models (same grade); trains NOT audited.
DECISIONS
- switch W135V_OLD=1 = wave 134 near HI cars. HI draws = number of distinct kinds among the HI cars (<= HI_CAP 6/4/10).
TESTS AND PERF
- PERF_CHECK=1 tools/perf_report.sh 0 1 2 (once; HIGH air step re-run alone with tools/air_perf.sh 2 after the 30 min tool limit cut it):
  LOW draws=69 total=90 prims 135k death=108 OK; MED 93/124 prims 274k death=140 OK; HIGH 106/141 prims 380k death=158 OK; AIR LOW PASS (heli 107, tank9 107), MED PASS (heli 134, tank9 126), HIGH PASS.
- PASS: test_vehicle_look_w135 (13/13; old FAIL 10), test_cars_v2, test_cars_v2_traffic, test_identity_w133, test_tanks_w127(+_b), test_airlook_w128, test_vehicles, test_vehicle_paint,
  test_vehicle_models, test_armour_w118, test_art_library, test_director_round2_c, test_garage, test_critic_w133, test_vehicle_overlap.
OPEN PROBLEMS
- LO near shell 15-42 m unchanged; near paint a little lighter than the real car; Cars v2 bodies not re-modelled; tanks/aircraft silhouettes still procedural (B-/B); skiff, rover C+; trains not audited.
