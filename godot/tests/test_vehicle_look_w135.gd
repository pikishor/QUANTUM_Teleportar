extends RefCounted
## WAVE 135 VEHICLES, owner round 9 item 5: "the cars etc. are not up to mark ... some look like lego based", and the wave 133 open item: a street car changed its SHAPE when
## it became a drivable car. The real main scene as a phone (touch forced, reward cards and hints on, 1200x540, MED), REAL fingers (tests/w116_fingers.gd).
##  DETAIL BAR  every roster kind as the game builds it (Vehicle.setup): a Cars v2 car keeps its lofted body (5k+ triangles, glass, wheels); every other model (tanks and the
##              other armour, helicopters, aeroplanes, boats, bikes, quads, scooters) has the plate normal map on every lit surface, no glow-coloured tyres / barrels / skids, a
##              paint that is not an emissive clay, chamfered plates instead of sharp blocks, armour in a matte camouflage.
##  SAME SHAPE  each of the 12 near traffic kinds is drawn near the camera with a mesh whose shape is the real car's (length, width, height and the roof line within a few cm).
##  BY FINGER   the stick walks the hero to a kerb car: it is drawn with its kind's exact mesh; ENTER by a finger: he drives THAT car, of the same kind and shape, and its model does
##              not change while GAS is held.
## Run: tools/test.sh tests/test_vehicle_look_w135.gd     (W135V_OLD=1 W135C_OLD=1: the wave 134 vehicles: the checks fail)

const TIMEOUT_SECONDS := 140
const SHAPE_MAX := 0.15                ## m: how far the near car's shape may be from the real car's (the coarser loft of the near car moves a roof step by a few cm)
const SHARP_MAX := 0.25                ## share of a procedural model's edge length that may be a sharp crease (70 degrees or more)
const Fingers := preload("res://tests/w116_fingers.gd")
var host: Node
var fg: Fingers


func _secs(s: float, act := Callable()) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await host.get_tree().process_frame
		if act.is_valid():
			act.call(float(Time.get_ticks_msec() - t0) / 1000.0)


func run(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://roam.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	host.get_tree().root.size = Vector2i(1200, 540)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	Game.set_quality(1)
	await TestLib.frames(host, 20)
	if Encounters.current != null:
		Encounters.current.enabled = false
	fg = Fingers.new(host)
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	var nt := NearTraffic.instance
	TestLib.check(p != null and vm != null and nt != null and fg.tc != null, "the main scene has the hero, the vehicles, the near traffic and the touch controls")
	if p == null or vm == null or nt == null:
		return
	_detail_bar(main)
	_same_shape(nt)
	await _by_finger(p, vm, nt)
	fg.up_all()


# --- detail bar ------------------------------------------------------------------------------------------------------------------------

func _detail_bar(main: Node) -> void:
	var cars_ok := 0
	var cars := 0
	var craft := 0
	var bad_normal: Array[String] = []
	var bad_glow: Array[String] = []
	var bad_clay: Array[String] = []
	var bad_blocks: Array[String] = []
	var bad_armour: Array[String] = []
	var chamfer_sum := 0.0
	var n_proc := 0
	for k: StringName in VehicleSpecs.ROSTER:
		var v := Vehicle.new()
		main.add_child(v)
		v.setup(k, null)
		v.activate(Vector3(3000.0, -200.0, 3000.0), 0.0)
		var vis := v.visual
		if vis.v2 != null:
			cars += 1
			var tris := _tris(vis.body.mesh) if vis.body != null else 0
			var glass := false
			if vis.body != null:
				for s in vis.body.mesh.get_surface_count():
					var m := vis.body.mesh.surface_get_material(s)
					glass = glass or (m != null and m.resource_name.contains("Glass"))
			if tris >= 4500 and glass:
				cars_ok += 1
		else:
			craft += 1
			var paint := vis.get(&"_body_mat") as BaseMaterial3D
			for mi: MeshInstance3D in DynamicFill._meshes(vis.model):
				if mi.mesh == null or not mi.visible or mi.name.contains("Disc"):
					continue
				for s in mi.mesh.get_surface_count():
					var m := mi.get_surface_override_material(s) as BaseMaterial3D
					if m == null:
						m = mi.mesh.surface_get_material(s) as BaseMaterial3D
					if m == null:
						continue
					var nm := String(m.resource_name)
					if nm.contains("Glass") or nm.contains("Glow") or nm.contains("Lamp") or nm.contains("light") or nm.contains("Underglow") or nm == "Blur" or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						continue
					if m.normal_texture == null or not m.normal_enabled:
						_note(bad_normal, "%s/%s/%s" % [k, mi.name, nm])
					if m != paint and m.emission_enabled and m.emission.s > 0.3 and m.emission_energy_multiplier > 0.04:
						_note(bad_glow, "%s/%s/%s (%s x%.2f)" % [k, mi.name, nm, m.emission.to_html(false), m.emission_energy_multiplier])
			if paint != null and paint.vertex_color_use_as_albedo and paint.emission_energy_multiplier > VehicleVisual.paint_glow() * 0.5:
				_note(bad_clay, "%s (x%.3f)" % [k, paint.emission_energy_multiplier])
			if vis.cls == &"tank" and paint != null and (paint.roughness < 0.6 or paint.detail_albedo == null):
				_note(bad_armour, "%s (rough %.2f, camo %s)" % [k, paint.roughness, str(paint.detail_albedo != null)])
			var sp: Dictionary = VehicleSpecs.SPECS.get(k, {})
			if sp.has("procedural") and vis.body != null:
				var ch := _sharp_share(vis.body.mesh)
				chamfer_sum += ch
				n_proc += 1
				if ch > SHARP_MAX:
					_note(bad_blocks, "%s (%.2f)" % [k, ch])
		v.deactivate()
		v.free()
	TestLib.check(cars > 15 and cars_ok == cars, "every Cars v2 kind keeps its lofted body with glass and wheels (%d of %d)" % [cars_ok, cars])
	TestLib.check(craft > 60 and bad_normal.is_empty(), "every lit surface of the %d other models has the plate normal map (%d without%s)" % [craft, bad_normal.size(), _first(bad_normal)])
	TestLib.check(bad_glow.is_empty(), "no tyre, barrel, skid or trim glows in the glow colour (purple / teal parts: %d%s)" % [bad_glow.size(), _first(bad_glow)])
	TestLib.check(bad_clay.is_empty(), "the paint of a one-surface model is not an emissive clay (its emissive floor tints every dark part: %d%s)" % [bad_clay.size(), _first(bad_clay)])
	TestLib.check(n_proc > 50 and bad_blocks.is_empty(), "the procedural models are chamfered plates, not sharp blocks (mean share of sharp 90 degree creases %.2f over %d models; over %.2f: %d%s)" % [chamfer_sum / maxf(n_proc, 1), n_proc, SHARP_MAX, bad_blocks.size(), _first(bad_blocks)])
	TestLib.check(bad_armour.is_empty(), "armour wears a matte camouflage, not a lacquer (%d%s)" % [bad_armour.size(), _first(bad_armour)])


static func _note(a: Array[String], s: String) -> void:
	a.append(s)


static func _first(a: Array[String]) -> String:
	return "" if a.is_empty() else ": " + ", ".join(a.slice(0, 4))


static func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += (idx.size() if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## Share of the edge length of a model that is a sharp crease (the two faces meet at 70 degrees or more): a model of plain boxes is all sharp creases, a chamfered or lofted one
## has its plates meeting through bevel strips (two 45 degree creases) or smooth rings. Edges are matched by their end points (the procedural meshes are triangle soups).
static func _sharp_share(m: Mesh) -> float:
	var edges := {}
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var nt := idx.size() / 3 if idx.size() > 0 else vv.size() / 3
		for t in nt:
			var ii := [idx[t * 3] if idx.size() > 0 else t * 3, idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1, idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2]
			var cr := (vv[ii[1]] - vv[ii[0]]).cross(vv[ii[2]] - vv[ii[0]])
			if cr.length() < 1e-7:
				continue
			var nn := cr.normalized()
			for e in 3:
				var pa: Vector3 = vv[ii[e]]
				var pb: Vector3 = vv[ii[(e + 1) % 3]]
				var ka := Vector3i((pa * 200.0).round())
				var kb := Vector3i((pb * 200.0).round())
				var key := [ka, kb] if str(ka) < str(kb) else [kb, ka]
				var ks := str(key)
				if edges.has(ks):
					(edges[ks] as Array).append(nn)
				else:
					edges[ks] = [pa.distance_to(pb), nn]
	var sharp := 0.0
	var total := 0.0
	for ks: String in edges:
		var e: Array = edges[ks]
		if e.size() != 3:
			continue
		var l: float = e[0]
		total += l
		if (e[1] as Vector3).dot(e[2] as Vector3) < cos(deg_to_rad(70.0)):
			sharp += l
	return sharp / maxf(total, 1e-4)


# --- same shape far / near / driven --------------------------------------------------------------------------------------------------

## The shape of a car mesh: length, width, height and the roof line (the highest point of the middle 0.8 m strip in 10 stations from nose to tail). Wheel vertices of a near mesh
## (part 6: placed by the shader) and the under-body plate are left out.
static func _shape(m: Mesh) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var pts: Array[Vector3] = []
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var mat := m.surface_get_material(s)
		var surf_name := mat.resource_name if mat != null else ""
		if surf_name == "Lod":
			continue
		for i in vv.size():
			if u2.size() == vv.size() and absf(u2[i].y - 6.0) < 0.5 and surf_name == "Near":
				continue
			var q := vv[i]
			if q.y < 0.05:
				continue
			lo = Vector3(lo.x, minf(lo.y, q.y), minf(lo.z, q.z))
			hi = Vector3(hi.x, maxf(hi.y, q.y), maxf(hi.z, q.z))
			if q.y > 0.3 and q.y < 0.8:                                # the width of the flanks (mirrors stand out above them)
				lo.x = minf(lo.x, q.x)
				hi.x = maxf(hi.x, q.x)
			if absf(q.x) < 0.4:
				pts.append(q)
	var ln := hi.z - lo.z
	var tris := PackedVector3Array()                                   # the roof line: the highest hit of a ray straight down on the centre line, at 10 places
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var nt := idx.size() / 3 if idx.size() > 0 else vv.size() / 3
		for t in nt:
			var i0 := idx[t * 3] if idx.size() > 0 else t * 3
			if u2.size() == vv.size() and absf(u2[i0].y - 6.0) < 0.5:
				continue
			var v0 := vv[i0]
			var v1 := vv[idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1]
			var v2 := vv[idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2]
			if minf(v0.x, minf(v1.x, v2.x)) > 0.05 or maxf(v0.x, maxf(v1.x, v2.x)) < -0.05:
				continue
			tris.append_array(PackedVector3Array([v0, v1, v2]))
	var roof := PackedFloat32Array()
	for b in 10:
		var z := lo.z + (float(b) + 0.5) / 10.0 * ln
		var top := 0.0
		for t in range(0, tris.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0.013, 20.0, z), Vector3.DOWN, tris[t], tris[t + 1], tris[t + 2])
			if hit != null:
				top = maxf(top, (hit as Vector3).y)
		roof.append(top)
	return {"len": ln, "wid": hi.x - lo.x, "hgt": hi.y, "roof": roof}


## The largest difference of two shapes in metres: length and width relative (x 0.1 m per 3 %: mirrors and plates differ by a few cm), height and the roof line absolute.
static func _shape_gap(a: Dictionary, b: Dictionary) -> float:
	var g := maxf(absf(a["len"] / b["len"] - 1.0) / 0.03 * 0.1, maxf(absf(a["wid"] / b["wid"] - 1.0) / 0.03 * 0.1, absf(a["hgt"] - b["hgt"])))
	for i in range(1, 9):
		g = maxf(g, absf(float(a["roof"][i]) - float(b["roof"][i])))
	return g


static func _real_shape(kind: StringName) -> Dictionary:
	var root := Game.load_model(CarV2.model_of(kind))
	if root == null:
		return {}
	var body := root.find_child("Body", true, false) as MeshInstance3D
	var out := _shape(body.mesh) if body != null else {}
	root.free()
	return out


func _same_shape(nt: NearTraffic) -> void:
	var ok := 0
	var worst := ""
	for k in NearTraffic.KINDS.size():
		var real := _real_shape(NearTraffic.KINDS[k])
		var near := _shape(nt.hi_mesh_of(k)) if nt.has_method(&"hi_mesh_of") else _shape(nt.mm_hi.mesh)
		var gap := _shape_gap(real, near) if not real.is_empty() else INF
		if OS.get_environment("W135_DEBUG") == "1":
			print("SHAPE %s gap %.3f near %.2f %.2f %.2f %s\n      real %.2f %.2f %.2f %s" % [NearTraffic.KINDS[k], gap, near["len"], near["wid"], near["hgt"], str(Array(near["roof"]).map(func(x: float) -> String: return "%.2f" % x)), real["len"], real["wid"], real["hgt"], str(Array(real["roof"]).map(func(x: float) -> String: return "%.2f" % x))])
		if gap <= SHAPE_MAX:
			ok += 1
		elif worst == "":
			worst = ": %s %.2f m off (near %.2f x %.2f x %.2f, real %.2f x %.2f x %.2f)" % [NearTraffic.KINDS[k], gap, near["len"], near["wid"], near["hgt"],
					real.get("len", 0.0), real.get("wid", 0.0), real.get("hgt", 0.0)]
	TestLib.check(ok == NearTraffic.KINDS.size(), "each of the %d street car kinds is drawn near the camera in the real car's shape (length, width, height, roof line within %.2f m: %d%s)" % [NearTraffic.KINDS.size(), SHAPE_MAX, ok, worst])


## The MultiMesh (and its node) that draws a car standing at `at` now, or null.
static func _drawn_by(nt: NearTraffic, at: Vector3) -> MultiMesh:
	var cands: Array = []
	if nt.hi_node != null and nt.hi_node.visible:
		cands.append(nt.mm_hi)
	cands.append(nt.mm)
	for mm: MultiMesh in cands:
		var buf := mm.buffer
		for i in mm.visible_instance_count:
			var o := i * 16
			if Vector2(buf[o + 3] - at.x, buf[o + 11] - at.z).length() < 0.3:
				return mm
	return null


func _by_finger(p: Player, vm: VehicleManager, nt: NearTraffic) -> void:
	var pc := ParkedCars.instance
	TestLib.check(pc != null, "the city has kerb cars")
	if pc == null:
		return
	# set-up: the hero 8 m in front of a kerb car near the start, the car straight ahead of the camera
	var cam := Game.camera
	var best := -1
	var best_d := INF
	var cf := -cam.global_transform.basis.z
	for i in pc._n:
		if not pc.car_alive(i):
			continue
		var to := pc.car_position(i) - cam.global_position
		to.y = 0.0
		var d := to.length()
		if d > 200.0:
			continue
		var lone := true                                               # not beside a real car (the starter car would take the ENTER)
		for c in vm.list:
			if is_instance_valid(c) and c.active and c.global_position.distance_to(pc.car_position(i)) < 20.0:
				lone = false
		if not lone:
			continue
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		TestLib.check(false, "a kerb car stands near the hero")
		return
	var car_at := pc.car_position(best)
	var kind := pc.car_kind(best)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	nt.enabled = false                                                # set-up: no moving street car in reach (ENTER takes the nearest car: a passing one is not what this check looks at)
	nt.set_tier(nt.quality)
	nt.reset()
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	p.teleport_to(car_at - fwd * 8.0 + Vector3(0.0, 0.5, 0.0))
	await _secs(0.8)
	var st := {"drawn": null}                                         # (a lambda gets copies of the locals: the state lives in a dictionary)
	await _secs(6.0, func(t: float) -> void:
		if OS.get_environment("W135_DEBUG") == "1" and fmod(t, 0.5) < 0.03:
			var dm := _drawn_by(nt, car_at)
			print("t %.1f hero-car %.1f m drawn %s alive %d" % [t, p.global_position.distance_to(car_at), "far" if dm == nt.mm else ("hi mask %d" % nt.hi_kinds_mask if dm == nt.mm_hi else "none"), pc._alive[best]])
		if p.global_position.distance_to(car_at) > 3.0 and pc._alive[best] == 1:
			var mm := _drawn_by(nt, car_at)
			if mm != null:
				st["drawn"] = mm
				st["mask"] = nt.hi_kinds_mask
			fg.stick(Vector2(0.0, -1.0))
		else:
			fg.stick(Vector2.ZERO))
	fg.stick(Vector2.ZERO)
	await _secs(0.3)
	var drawn: MultiMesh = st["drawn"]
	var k := NearTraffic.KINDS.find(kind)
	var exact: bool = drawn == nt.mm_hi and k >= 0 and NearTraffic.kinds_on and (st.get("mask", 0) >> k) & 1 == 1
	TestLib.check(exact, "walking up by the stick, the kerb %s is drawn with the exact mesh of its kind (%s)" % [kind, "kind mesh" if exact else ("shared HI mesh" if drawn == nt.mm_hi else ("far mesh" if drawn == nt.mm else "not seen"))])
	if OS.get_environment("W135_DEBUG") == "1":
		print("before ENTER: hero-car %.2f m, kerb edge %d, label %s" % [p.global_position.distance_to(car_at), pc.car_near(p.global_position, 3.0), fg.button_label(&"interact")])
		for c in vm.list:
			if is_instance_valid(c) and c.active:
				print("  real %s at %.1f m" % [c.kind, c.global_position.distance_to(p.global_position)])
	var used := fg.press(4, &"interact")
	await _secs(0.25)
	fg.up(4)
	await _secs(0.9)
	var car := p.get(&"vehicle") as Vehicle
	TestLib.check(used and car != null and car.kind == kind, "ENTER by a finger: he sits in that kerb car, a %s (%s)" % [kind, car.kind if car != null else "none"])
	if car == null:
		return
	var body0: Mesh = car.visual.body.mesh if car.visual.body != null else null
	var real := _shape(body0) if body0 != null else {}
	var near := _shape(nt.hi_mesh_of(k)) if (drawn == nt.mm_hi and k >= 0) else (_shape(drawn.mesh) if drawn != null else {})
	var gap := _shape_gap(real, near) if not real.is_empty() and not near.is_empty() else INF
	TestLib.check(gap <= SHAPE_MAX, "the car he drives has the shape the street car was drawn in (%.2f m apart)" % gap)
	fg.press(5, &"move_forward")
	await _secs(2.5)
	fg.up(5)
	await _secs(0.3)
	TestLib.check(car.visual.body != null and car.visual.body.mesh == body0 and car.kind == kind, "driving it with GAS held, its model and kind do not change (%.1f m driven)" % car.global_position.distance_to(car_at))
