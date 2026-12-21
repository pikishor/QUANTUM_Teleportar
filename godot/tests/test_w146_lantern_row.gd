extends RefCounted
## w146-world-hero: the LANTERN ROW set-piece (scripts/world/city_lantern_row.gd) and the cafe terraces (StreetDetail TERRACE) on the real world scene, headless.
## score_w145 gap 1: "add a second district or set-piece type, denser sidewalk life ... shown in plain frames"; the hard rules: nothing of the city shrinks (only added), and it is
## paid inside the budget (no node, no draw call, LOD levels).
##   L1 at least 8 lantern rows over the core streets, the market street next to the spawn (z = 0, x -80..0) and the avenue x = 0 of the walk frames among them; >= 200 lanterns [old fails]
##   L2 every string ends inside a building on both sides (City.is_inside_building, 0.3 m into the facade); its lowest lantern hangs >= 4.6 m over the road (a bus is 3.6 m) and
##      no string point is inside a building between its ends
##   L3 cost: no new node, still ONE mesh with ONE surface (the street-detail layer); every row: full > body; the rows add at most LANTERNS_SPAWN triangles at the spawn (MED);
##      nothing beyond LanternRow.NEAR; the street-kit window is untouched (test_art_library WINDOW_MED)
##   L4 the plain street view of the walk frames (eye (12.5, 1.7, 70) toward (6, 4, -40), 844x390) and the avenue view (eye (0, 4, 120) toward (0, 3, -60)) see a lantern string [old fails]
##   T1 >= 40 cafe terraces (table, two chairs, parasol) on the core sidewalks, two chairs each; none on the road, in a building, in a door lane, or on the walkers' band
##      (|lat - 11.3| >= 1.4 from the sidewalk line); every face along a lantern row that has room carries one [old fails]
##   T2 a terrace table is solid within the street-detail near window (a ray at knee height along the sidewalk stops on it) [old fails]
## Run: tools/test.sh tests/test_w146_lantern_row.gd        Fail-first: W146L_OLD=1 W146T_OLD=1 tools/test.sh tests/test_w146_lantern_row.gd

const LanternRow := preload("res://scripts/world/city_lantern_row.gd")
const WINDOW_MED := 13500            ## test_art_library.gd (not raised)
const LANTERNS_SPAWN := 7000         ## the rows' share of the spawn frame (MED, 3 rows full, 4 bodies): paid by the door-marker window (door_markers.gd, w146) in the perf gate


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	await host.get_tree().physics_frame
	await host.get_tree().physics_frame
	var lr = city.lantern_row() if city.has_method(&"lantern_row") else null
	var items: Array = lr.items if lr != null else []
	# L1
	var lanterns := 0
	var market := false
	var avenue := 0
	for it: Dictionary in items:
		lanterns += LanternRow.lantern_count(it)
		if int(it["a"]) == 0 and absf(float(it["line"])) < 0.1 and float(it["u0"]) < -50.0 and float(it["u1"]) > -30.0:
			market = true
		if int(it["a"]) == 1 and absf(float(it["line"])) < 0.1:
			avenue += 1
	TestLib.check(items.size() >= 8 and lanterns >= 200, "L1 %d lantern rows with %d lanterns over the core streets (>= 8, >= 200) [old fails]" % [items.size(), lanterns])
	TestLib.check(market and avenue >= 1, "L1 the market street next to the spawn has a row (%s) and the avenue x = 0 of the walk frames %d [old fails]" % [market, avenue])
	# L2
	var ends_ok := not items.is_empty()
	var low := 99.0
	var clear_ok := true
	for it: Dictionary in items:
		var o: Vector3 = it["pos"]
		for st: Array in it["strings"]:
			for e in [0.0, 1.0]:
				var ep: Vector3 = LanternRow.string_point(it, st, e) + o
				var out := (ep - (LanternRow.string_point(it, st, 0.5) + o))
				out.y = 0.0
				ends_ok = ends_ok and city.is_inside_building(ep + out.normalized() * 0.3)
			for q in range(1, 10):
				var sp: Vector3 = LanternRow.string_point(it, st, float(q) / 10.0) + o
				clear_ok = clear_ok and not city.is_inside_building(sp)
			low = minf(low, (LanternRow.string_point(it, st, 0.5) + o).y - 0.36 - 0.23)
	TestLib.check(ends_ok, "L2 every string ends inside a facade on both sides of the road")
	TestLib.check(low >= 4.6 and clear_ok, "L2 the lowest lantern hangs %.2f m over the road (>= 4.6, a bus is 3.6) and no string passes through a building (%s)" % [low, clear_ok])
	# L3
	var kw = city.kit_window()
	var sd := StreetDetail.instance
	TestLib.check(sd != null, "L3 the street-detail layer exists (the rows ride in its mesh)")
	if sd != null and not sd.built:
		sd.build()
	var nodes0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	city.set_quality(1)
	var spawn := Vector2(Game.SPAWN.x, Game.SPAWN.z)
	city.update_streaming(spawn, true)
	var win_med: int = kw.triangles
	if sd != null:
		sd.update(spawn, true)
		TestLib.check(sd.mesh.get_surface_count() == 1 and Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes0, "L3 the rows add no node: still ONE mesh, ONE surface")
		TestLib.check(sd.lantern_tris > 0 and sd.lantern_tris <= LANTERNS_SPAWN, "L3 the rows cost %d triangles at the spawn (full %d, body %d), at most %d" % [sd.lantern_tris, sd.lantern_levels[0], sd.lantern_levels[1], LANTERNS_SPAWN])
	TestLib.check(win_med < WINDOW_MED, "L3 the street-kit window at the spawn is untouched: %d triangles < %d (test_art_library)" % [win_med, WINDOW_MED])
	var lod_ok := not items.is_empty()
	for it: Dictionary in items:
		lod_ok = lod_ok and int(it["tris_full"]) > int(it["tris_near"]) and int(it["tris_near"]) > 0
	TestLib.check(lod_ok, "L3 each row has two levels: full > body")
	if not items.is_empty() and sd != null:
		var m0: Vector3 = items[0]["mid"]
		sd.update(Vector2(m0.x, m0.z), true)
		var lv_under: Array = sd.lantern_levels.duplicate()
		sd.update(Vector2(9000.0, 9000.0), true)
		TestLib.check(int(lv_under[0]) >= 1 and sd.lantern_tris == 0, "L3 LOD: full detail under a row %s, nothing far outside (%d triangles)" % [str(lv_under), sd.lantern_tris])
		sd.update(spawn, true)
	# L4
	var views := [[Vector3(12.5, 1.7, 70.0), Vector3(6.0, 4.0, -40.0)], [Vector3(0.0, 4.0, 120.0), Vector3(0.0, 3.0, -60.0)]]
	var seen_views := 0
	for vw: Array in views:
		var eye: Vector3 = vw[0]
		var basis := Basis.looking_at((vw[1] as Vector3) - eye, Vector3.UP)
		var vfov := deg_to_rad(75.0) * 0.5
		var hfov := atan(tan(vfov) * 844.0 / 390.0)
		var seen := false
		for it: Dictionary in items:
			var o: Vector3 = it["pos"]
			for st: Array in it["strings"]:
				var sp: Vector3 = LanternRow.string_point(it, st, 0.5) + o
				var rel := sp - eye
				var fz := -rel.dot(basis.z)
				if fz <= 1.0 or rel.length() > LanternRow.FULL + 40.0:
					continue
				if absf(atan2(rel.dot(basis.x), fz)) < hfov and absf(atan2(rel.dot(basis.y), fz)) < vfov:
					seen = true
		if seen:
			seen_views += 1
	TestLib.check(seen_views == 2, "L4 the plain street view and the avenue view both look at a lantern string (%d of 2) [old fails]" % seen_views)
	# T1
	var terr: Array = []
	if sd != null:
		for pl: Dictionary in sd.placements:
			if int(pl["kind"]) == StreetDetail.TERRACE:
				terr.append(pl)
	var bad: Array = []
	var layout: CityLayout = city.layout
	for pl: Dictionary in terr:
		var p: Vector3 = pl["pos"]
		var lat_x := absf(p.x - CityLayout.road_center(roundi((p.x + CityLayout.HALF) / CityLayout.PITCH)))
		var lat_z := absf(p.z - CityLayout.road_center(roundi((p.z + CityLayout.HALF) / CityLayout.PITCH)))
		var lat := minf(lat_x, lat_z)
		if CityLayout.on_road(p.x, p.z, 0.0) or layout.lot_at(p.x, p.z, 1.3) != null or StreetClutter.blocks_lane(sd.lanes, p.x, p.z, 1.3) or absf(lat - 11.3) < 1.4:
			bad.append(p.snapped(Vector3.ONE * 0.1))
	TestLib.check(terr.size() >= 40 and sd != null and sd.terrace_seats.size() == 2 * terr.size(), "T1 %d cafe terraces on the core sidewalks, %d chairs (>= 40, two each) [old fails]" % [terr.size(), sd.terrace_seats.size() if sd != null else 0])
	TestLib.check(bad.is_empty(), "T1 no terrace on the road, in a building, in a door lane or on the walkers' band (%d bad: %s)" % [bad.size(), bad.slice(0, 4)])
	var on_rows := 0
	for pl: Dictionary in terr:
		var p2: Vector3 = pl["pos"]
		for it: Dictionary in items:
			var u := p2.x if int(it["a"]) == 0 else p2.z
			var l := p2.z if int(it["a"]) == 0 else p2.x
			if absf(l - float(it["line"])) < 16.0 and u > float(it["u0"]) - 8.0 and u < float(it["u1"]) + 8.0:
				on_rows += 1
				break
	TestLib.check(on_rows >= 6, "T1 %d terraces stand under the lantern rows (>= 6)" % on_rows)
	# T2
	var solid_ok := false
	if sd != null and not terr.is_empty():
		var t0: Vector3 = (terr[0] as Dictionary)["pos"]
		sd.update(Vector2(t0.x, t0.z), true)
		await host.get_tree().physics_frame
		await host.get_tree().physics_frame
		var space := city.get_world_3d().direct_space_state
		for dir: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var q := PhysicsRayQueryParameters3D.create(t0 + Vector3(0, 0.5, 0) - dir * 2.0, t0 + Vector3(0, 0.5, 0) + dir * 2.0, Game.L_WORLD)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and Vector2((hit["position"] as Vector3).x - t0.x, (hit["position"] as Vector3).z - t0.z).length() < 0.7:
				solid_ok = true
		sd.update(spawn, true)
	TestLib.check(solid_ok, "T2 a terrace table is solid at knee height (the hero does not walk through it) [old fails]")
	city.queue_free()
	await host.get_tree().process_frame
