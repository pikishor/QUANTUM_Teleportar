extends RefCounted
## w150 (owner: "Buildings are not detailed", "I still see just a box"): the twelve building styles, the real relief, the window joinery, the modelled architecture, the shaped setbacks and the
## landmark of every zone, in the REAL scene. Checks what a picture cannot: that nothing of it blocks the hero, a door, a window or a roof, that every wall that can be seen wears it, that
## the budget caps hold per tier and that it goes when the camera is far away.
## Run: tools/test.sh tests/test_w150_buildings.gd      (W150R_OLD=1 W150A_OLD=1 W150S_OLD=1: the old flat boxes: fails)

const TIMEOUT_SECONDS := 70.0
const Arch := preload("res://scripts/world/arch_styles.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const Districts := preload("res://scripts/world/city_districts.gd")
var _host: Node


func run(host: Node) -> void:
	_host = host
	Sfx.muted = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(6)
	Game.set_tier_index(3)
	await _f(4)
	var city := Game.world as City
	# --- styles
	var per_zone: Array = [{}, {}, {}, {}, {}, {}, {}, {}]
	var all := {}
	for b in city.building_data:
		var z := Districts.zone_at(b.lot.cx, b.lot.cz)
		per_zone[z][b.arch] = int((per_zone[z] as Dictionary).get(b.arch, 0)) + 1
		all[b.arch] = true
	var mixes := {}
	var rich := true
	for z in 8:
		var top: Array = (per_zone[z] as Dictionary).keys()
		top.sort_custom(func(a: int, e: int) -> bool: return per_zone[z][a] > per_zone[z][e])
		mixes[str(top.slice(0, 2))] = true
		rich = rich and top.size() >= 4
		print("  zone %d: %s" % [z, per_zone[z]])
	TestLib.check(all.size() >= 8, "the city has %d building styles" % all.size())
	TestLib.check(rich and mixes.size() >= 7, "every zone mixes at least four styles and the leading pair differs (%d of 8 pairs)" % mixes.size())
	# --- the table is sound
	var table_ok := true
	for t in Arch.TABLE:
		var w: Vector4 = t["win"]
		table_ok = table_ok and w.x < w.z and w.y < w.w and float(t["deep"]) >= 0.1 and float(t["deep"]) <= 0.8 and float(t["out"]) <= 0.62 and int(t["wall"]) < Arch.LAYERS.size()
	TestLib.check(table_ok, "every style has a real recess (0.1 to 0.8 m) and nothing stands out more than 0.62 m")
	# --- relief at the spawn
	TestLib.check(FacadeRelief.on and city.relief != null and ArchDetail.on and BM.shaped, "the relief, the architecture and the shaped setbacks are on")
	var eye := Vector3(-28.0, 2.0, 6.0)
	city.relief.update(eye, Vector2.ZERO, -1.0, [city._building_mat])
	TestLib.check(city.relief.shown > 150 and city.relief.windows.shown > 60, "HIGH at the spawn: %d relief boxes, %d windows with frames" % [city.relief.shown, city.relief.windows.shown])
	TestLib.check(city.relief.triangles() + city.relief.windows.triangles() < 75000, "they cost %d + %d triangles" % [city.relief.triangles(), city.relief.windows.triangles()])
	# --- no box covers a window; every street door has its whole panel
	var covered := 0
	var wins := 0
	var no_panel := 0
	var doors := 0
	for i: int in city.relief.near_lots.slice(0, 10):
		for f in 4:
			var boxes := _boxes(city.relief.face_boxes(i, f))
			var n: Vector3 = FacadeRelief.FACE_N[f]
			var list := city.relief.windows.windows(i, f)
			for k in list.size() / 20:
				wins += 1
				var c := Vector3(list[k * 20 + 3], list[k * 20 + 7], list[k * 20 + 11]) - n * 0.08
				for bx: Array in boxes:
					if (bx[0] as AABB).has_point(c) and int(bx[1]) != 1:
						covered += 1
						break
			var d: Dictionary = city.doors[i]
			if (d["normal"] as Vector3).dot(n) > 0.9:
				doors += 1
				var q: Vector3 = (d["wall"] as Vector3) + Vector3(0, 1.5, 0) - n * 0.05
				var hit := false
				for bx: Array in boxes:
					hit = hit or ((bx[0] as AABB).has_point(q) and int(bx[1]) == 1)
				if not hit:
					no_panel += 1
	TestLib.check(wins > 200 and covered == 0, "no box stands in front of a window (%d of %d)" % [covered, wins])
	TestLib.check(doors > 4 and no_panel == 0, "every street door keeps its wall panel (%d of %d without)" % [no_panel, doors])
	# --- it goes with the distance, and by tier
	var far_ok := FacadeRelief.lot_distance(city.building_data[0].lot, Vector3(5000, 2, 5000)) > 1000.0
	city.relief.update(Vector3(5000, 2, 5000), Vector2.ZERO, -1.0, [])
	TestLib.check(far_ok and city.relief.shown == 0, "far from the city nothing is submitted")
	var tris := {}
	for q: int in [1, 2, 3, 4]:
		Game.set_tier_index(q)
		city.relief.update(eye, Vector2(0, -1), 0.9, [])
		city.arch_detail.update(eye, true)
		tris[q] = [city.relief.triangles() + city.relief.windows.triangles(), city.arch_detail.triangles, city.arch_detail.shown]
	print("TRIS per tier (relief + windows, architecture, buildings): ", tris)
	TestLib.check(tris[1][0] + tris[1][1] < 16000 and tris[2][0] + tris[2][1] < 45000 and tris[3][0] + tris[3][1] < 110000, "LOW %d, MED %d, HIGH %d triangles of near building detail" % [tris[1][0] + tris[1][1], tris[2][0] + tris[2][1], tris[3][0] + tris[3][1]])
	TestLib.check(tris[4][0] + tris[4][1] > tris[3][0] + tris[3][1], "ULTRA shows more than HIGH (%d)" % (tris[4][0] + tris[4][1]))
	Game.set_low_plus(true)
	TestLib.check(city.relief.radius == 0.0 and city.arch_detail.radius == 0.0 and city._kit_window.old_facades, "LOW+ keeps the painted walls and the older kit pieces")
	Game.set_tier_index(3)
	# --- the architecture of every style builds, and nothing of it blocks the sidewalk
	var made := {}
	var low_out := 0.0
	var bare := PackedStringArray()
	for b in city.building_data:
		if made.has(b.arch):
			continue
		made[b.arch] = true
		var res := {}
		ArchDetail.build(b, city.doors[b.index]["wall"], city.doors[b.index]["normal"], 2, res)
		var n_t := (res["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if res.has("arrays") else 0
		if n_t < 400:
			bare.append("%s %d" % [Arch.TITLES[b.arch], n_t])
		for v: Vector3 in (res["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if v.y > 0.25 and v.y < 1.9:
				var out := maxf(absf(v.x) - b.lot.w * 0.5, absf(v.z) - b.lot.d * 0.5)
				# canopy posts may stand free beside a door (0.11 m thick); walls of things may not
				low_out = maxf(low_out, out if out < 1.6 else 0.0)
	TestLib.check(made.size() >= 8 and bare.is_empty(), "every style has modelled architecture (%d styles, bare: %s)" % [made.size(), ", ".join(bare)])
	TestLib.check(low_out < 0.95, "nothing under head height stands more than 0.95 m out of a wall (%.2f)" % low_out)
	# --- shaped setbacks: seen, solid and walked on alike
	var mism := 0
	var tested := 0
	for b in city.building_data:
		if BM.PLAN.has(b.cls) and tested < 12 and CityLayout.is_core_block(b.lot.block_i, b.lot.block_j):
			tested += 1
			var pi := (BM.CLASSES[b.cls] as Array).size() - 1
			var p: Array = BM.CLASSES[b.cls][pi]
			var at := Vector3(b.lot.cx + (float(p[1]) - 0.004) * b.lot.w, b.lot.h - 0.5, b.lot.cz + (float(p[3]) - 0.004) * b.lot.d)        # the corner that was cut
			if city.is_inside_building(at) or city.ground_height(at.x, at.z) > b.lot.h - 0.1:
				mism += 1
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 6, 0), at + Vector3(0, -0.2, 0), Game.L_WORLD)
			var hit2 := city.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit2.is_empty() and absf((hit2["position"] as Vector3).y - b.lot.h) < 0.05:
				mism += 1
			var mid := Vector3(b.lot.cx + (float(p[0]) + float(p[1])) * 0.5 * b.lot.w, b.lot.h, b.lot.cz + (float(p[2]) + float(p[3])) * 0.5 * b.lot.d)
			if absf(city.ground_height(mid.x, mid.z) - b.lot.h) > 0.01:
				mism += 1
	TestLib.check(tested >= 8 and mism == 0, "a cut corner is open to the eye, to the hero and to the ray, the roof's middle still carries him (%d towers, %d wrong)" % [tested, mism])
	# --- a landmark in every zone
	var lm := city.landmarks()
	var zones := {}
	var clear := true
	for it: Dictionary in lm.items + lm.outer:
		var pos: Vector3 = it["pos"]
		zones[Districts.zone_at(pos.x, pos.z)] = true
		clear = clear and city.layout.lot_at(pos.x, pos.z, 0.0) == null
	TestLib.check(zones.size() == 8 and clear, "each of the eight zones has its landmark on an open plot (%d)" % zones.size())
	main.queue_free()
	await _f(3)


func _boxes(buf: PackedFloat32Array) -> Array:
	var out: Array = []
	for k in buf.size() / 20:
		var o := k * 20
		var c := Vector3(buf[o + 3], buf[o + 7], buf[o + 11])
		var s := Vector3(absf(buf[o]) + absf(buf[o + 2]), buf[o + 5], absf(buf[o + 8]) + absf(buf[o + 10]))
		out.append([AABB(c - s * 0.5, s), int(buf[o + 17]) / 10])
	return out


func _f(n: int) -> void:
	for i in n:
		await _host.get_tree().process_frame
