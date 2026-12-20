extends RefCounted
## w145-city-world: THE SKYWAY set-piece (scripts/world/city_skyway.gd) on the real world scene, headless. score_w144 gap 1: "new districts or set-pieces ... shown in
## plain walk frames"; the hard rule: nothing of the city shrinks, and the bridges are paid inside the budget (no node, no draw call, a three-level LOD).
##   S1 at least 5 sky bridges over the core streets, 12 m or more over the road, spans 18..34 m, at least Skyway.SPACING m apart [old fails]
##   S2 each end is inside a building at the deck and at the roof (City.is_inside_building); the middle stands over the open road (no building, no landmark)
##   S3 cost: no new node, still ONE mesh with ONE surface (the street-detail layer); full within Skyway.FULL, body to Skyway.NEAR, a silhouette of at most 24
##      triangles to Skyway.FAR, nothing beyond; at most BRIDGES_SPAWN triangles at the spawn; the street-kit window keeps test_art_library's WINDOW_MED budget
##   S4 physics: a ray down onto a bridge lands on its roof; a car-height ray along the road under it passes [old fails]
##   S5 the street view of the walk frames (bot_w144_hero_city.gd street_*: eye (12.5, 1.7, 70) toward (6, 4, -40)) has a bridge in its 844x390 frame [old fails]
## Run: tools/test.sh tests/test_w145_skyway.gd        Fail-first: W145S_OLD=1 tools/test.sh tests/test_w145_skyway.gd

const Skyway := preload("res://scripts/world/city_skyway.gd")
const KitWindow := preload("res://scripts/world/city_kit_window.gd")
const WINDOW_MED := 13500            ## test_art_library.gd (not raised)
const BRIDGES_SPAWN := 2600          ## the bridges' share of the frame at the spawn (MED, 10 bridges): paid by the coarser skinned shadow LOD (about 7k triangles freed, shadow_proxy.gd)


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	await host.get_tree().physics_frame
	await host.get_tree().physics_frame
	var sw = city.skyway()
	var items: Array = sw.items if sw != null else []
	# S1
	TestLib.check(items.size() >= 5, "S1 the SKYWAY has %d sky bridges (>= 5) [old fails]" % items.size())
	var spaced := true
	var sane := true
	for i in items.size():
		var it: Dictionary = items[i]
		var m: Vector3 = it["mid"]
		sane = sane and float(it["span"]) >= Skyway.SPAN_MIN and float(it["span"]) <= Skyway.SPAN_MAX and m.y >= 12.0 \
				and absf(m.x) <= CityLayout.CORE_HALF and absf(m.z) <= CityLayout.CORE_HALF
		for j in range(i + 1, items.size()):
			var m2: Vector3 = items[j]["mid"]
			spaced = spaced and Vector2(m.x, m.z).distance_to(Vector2(m2.x, m2.z)) >= Skyway.SPACING - 0.01
	TestLib.check(sane and spaced and not items.is_empty(), "S1 every bridge is in the core, 12 m or more up, 18..34 m long, %.0f m apart" % Skyway.SPACING)
	# S2
	var ends_ok := true
	var mid_ok := true
	for it: Dictionary in items:
		var xf: Transform3D = Skyway.xform(it)
		var span: float = it["span"]
		for x in [0.3, span - 0.3]:
			for y in [0.3, Skyway.TUBE_H - 0.1]:
				ends_ok = ends_ok and city.is_inside_building(xf * Vector3(x, y, 0.0))
		for y2 in [0.3, Skyway.TUBE_H - 0.1, -10.0]:
			var pm: Vector3 = xf * Vector3(span * 0.5, y2, 0.0)
			mid_ok = mid_ok and (pm.y < 0.5 or not city.is_inside_building(pm))
		var road := (xf * Vector3(span * 0.5, 0.0, 0.0))
		mid_ok = mid_ok and city.ground_height(road.x, road.z) < 0.5
	TestLib.check(ends_ok and not items.is_empty(), "S2 both ends of every tube sit inside a building at the deck and the roof")
	TestLib.check(mid_ok and not items.is_empty(), "S2 the middle of every bridge is over the open street")
	# S3
	var kw = city.kit_window()
	var sd := StreetDetail.instance
	TestLib.check(sd != null, "S3 the street-detail layer exists (the bridges ride in its mesh)")
	if sd != null and not sd.built:
		sd.build()
	var nodes0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	city.set_quality(1)
	var spawn := Vector2(Game.SPAWN.x, Game.SPAWN.z)
	city.update_streaming(spawn, true)
	var win_med: int = kw.triangles
	if sd != null:
		sd.update(spawn, true)
		TestLib.check(sd.mesh.get_surface_count() == 1 and Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes0, "S3 the bridges add no node: still ONE mesh, ONE surface")
		TestLib.check(sd.setpiece_tris > 0 and sd.setpiece_tris <= BRIDGES_SPAWN, "S3 the bridges cost %d triangles at the spawn (full %d, body %d, silhouette %d), at most %d" % [sd.setpiece_tris, sd.setpiece_levels[0], sd.setpiece_levels[1], sd.setpiece_levels[2], BRIDGES_SPAWN])
	TestLib.check(win_med < WINDOW_MED, "S3 the street-kit window at the spawn is untouched: %d triangles < %d (test_art_library)" % [win_med, WINDOW_MED])
	var lod_ok := not items.is_empty()
	for it: Dictionary in items:
		var tf := Skyway.triangle_count(it["full"])
		var tn := Skyway.triangle_count(it["near"])
		var t0 := Skyway.triangle_count(it["far"])
		lod_ok = lod_ok and t0 <= 24 and tn > 3 * t0 and tf > tn
	TestLib.check(lod_ok, "S3 each bridge has three levels: full > body > a silhouette of at most 24 triangles")
	if not items.is_empty() and sd != null:
		var m0: Vector3 = items[0]["mid"]
		sd.update(Vector2(m0.x, m0.z), true)
		var lv_under: Array = sd.setpiece_levels.duplicate()
		sd.update(Vector2(m0.x, m0.z) + Vector2(Skyway.NEAR + 120.0, 0.0).rotated(0.3), true)
		var lv_far: Array = sd.setpiece_levels.duplicate()
		sd.update(Vector2(9000.0, 9000.0), true)
		TestLib.check(int(lv_under[0]) >= 1 and int(lv_far[2]) >= 1 and sd.setpiece_tris == 0, "S3 LOD: full detail under a bridge %s, silhouettes from %.0f m %s, nothing far outside" % [str(lv_under), Skyway.NEAR, str(lv_far)])
		sd.update(spawn, true)
	# S4
	var space := city.get_world_3d().direct_space_state
	var down_ok := not items.is_empty()
	var under_ok := not items.is_empty()
	for it: Dictionary in items:
		var m: Vector3 = it["mid"]
		var q := PhysicsRayQueryParameters3D.create(m + Vector3(0.0, 40.0, 0.0), m + Vector3(0.0, -2.0, 0.0), Game.L_WORLD)
		var hit := space.intersect_ray(q)
		down_ok = down_ok and not hit.is_empty() and absf((hit["position"] as Vector3).y - (m.y + Skyway.TUBE_H)) < 0.8
		var xf: Transform3D = Skyway.xform(it)
		var along: Vector3 = xf.basis.z.normalized()
		var road: Vector3 = xf * Vector3(float(it["span"]) * 0.5, 0.0, 0.0)
		road.y = 2.5
		var q2 := PhysicsRayQueryParameters3D.create(road - along * 15.0, road + along * 15.0, Game.L_WORLD)
		under_ok = under_ok and space.intersect_ray(q2).is_empty()
	TestLib.check(down_ok, "S4 a ray down onto every bridge lands on its roof [old fails]")
	TestLib.check(under_ok, "S4 a car-height ray along the road under every bridge passes")
	# S5
	var eye := Vector3(12.5, 1.7, 70.0)
	var cam := Camera3D.new()
	cam.fov = 75.0
	host.add_child(cam)
	cam.global_transform = Transform3D(Basis.looking_at(Vector3(6.0, 4.0, -40.0) - eye, Vector3.UP), eye)
	var seen := 0
	var vp := Vector2(844.0, 390.0)
	for it: Dictionary in items:
		var m: Vector3 = it["mid"]
		if cam.is_position_behind(m) or eye.distance_to(m) > 400.0:
			continue
		var fwd := -cam.global_transform.basis.z
		var rel := m - eye
		var vfov := deg_to_rad(cam.fov) * 0.5
		var hfov := atan(tan(vfov) * vp.x / vp.y)
		var lx := rel.dot(cam.global_transform.basis.x)
		var ly := rel.dot(cam.global_transform.basis.y)
		var lz := rel.dot(fwd)
		if lz > 1.0 and absf(lx / lz) < tan(hfov) and absf(ly / lz) < tan(vfov):
			seen += 1
	TestLib.check(seen >= 1, "S5 the walk frames' street view holds %d sky bridge(s) [old fails]" % seen)
	cam.queue_free()
	city.queue_free()
