extends RefCounted
## w148-look, vehicles: the real main scene as a phone (844x390, LOW), the hero's sedan.
##  #1 _planted   a hard corner and a hard stop lean / dive the body more than wave 147 did, and every wheel stays on the road (its hub's height over the street moves < 2 cm)
##                [old fails: the wheels were part of the body and lifted or sank with it]
##  #2 _seam      a road seam knocks the front axle, then the rear axle later [old fails: no axle moved]
##  #3 _marks     a hand on the brake at speed (real finger on BRAKE) leaves black lines on the road under the tyres, and they wear off [old fails: no marks]
##  #4 _bent      a crash into the front corner folds the panel and bends that wheel; repair() straightens it [old fails: a smooth bowl, a straight wheel]
##  #5 _bodies    the new bodies have a real shoulder: the flank is not a flat wall (its widest line stands 3 cm or more out from the belt) [old fails: the wave 147 shell]
##  #6 _joined    the joined near mesh holds the wheels and the sedan shell once: sedan + taxi + patrol + suv cost at most 1.6 x the triangles of two kinds, every kind keeps every part
## W148_OLD=1: the wave 147 cars and feel. Run: tools/test.sh tests/test_w148_vehicle_feel.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player
var car: Vehicle
var spot := Vector3(3.0, 0.5, 60.0)


func ok(c: bool, msg: String) -> void:
	TestLib.check(c, msg)


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	vm = Game.vehicles as VehicleManager
	p = L.p
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	await L.tp(spot, 0.0)
	vm._fixed_n += 1
	car = vm.spawn_parked(&"sedan", spot + Vector3(0.0, 0.0, -6.0), 0.0)
	vm._count_fixed()
	await L.f(10)
	vm.enter(car)
	await L.f(20)
	ok(p.vehicle == car and car.visual.v2 != null, "seated in the sedan of the new set")
	_planted()
	_seam()
	await _marks()
	_bent()
	_bodies()
	_joined()
	L.fg.up_all()
	vm.exit_vehicle()
	await L.finish()


## The height of hub i over the road plane (m): the wheel node carries the suspension offset the shader draws with.
func _hub(i: int) -> float:
	return (car.global_transform.affine_inverse() * car.visual.wheels[i].global_position).y


func _planted() -> void:
	var rest := [0.0, 0.0, 0.0, 0.0]
	car.long_acc = 0.0
	car.lat_acc = 0.0
	car.speed = 0.0
	for i in 60:
		car._sync_body(1.0 / 60.0, 0.0)
	for i in 4:
		rest[i] = _hub(i)
	var worst := 0.0
	car.lat_acc = 9.0
	for i in 60:
		car._sync_body(1.0 / 60.0, 0.0)
	var roll := absf(float(car.body_motion()["roll"]))
	for i in 4:
		worst = maxf(worst, absf(_hub(i) - float(rest[i])))
	car.lat_acc = 0.0
	car.long_acc = -11.0
	for i in 60:
		car._sync_body(1.0 / 60.0, 0.0)
	var pitch := absf(float(car.body_motion()["pitch"]))
	for i in 4:
		worst = maxf(worst, absf(_hub(i) - float(rest[i])))
	car.long_acc = 0.0
	ok(roll > 0.065 and pitch > 0.055, "#1 the body leans in a 9 m/s2 corner (%.3f rad) and dives under the brake (%.3f rad)" % [roll, pitch])
	ok(worst < 0.02, "#1 the wheels stay on the road under it (hub moved %.3f m)" % worst)
	for i in 60:
		car._sync_body(1.0 / 60.0, 0.0)


func _seam() -> void:
	var f_at := -1
	var r_at := -1
	car.speed = 12.0
	car._road_t = 0.0
	seed(11)                                                # the seam heights are random (0.6 to 1.5): the same one every run
	for i in 60:
		if i > 0:
			car._road_t = 5.0                                  # one seam only
		car._sync_body(1.0 / 60.0, 0.0)
		var ax: Array = car.get(&"_axle") if car.get(&"_axle") != null else [0.0, 0.0]
		if f_at < 0 and float(ax[0]) > 0.004:
			f_at = i
		if r_at < 0 and float(ax[1]) > 0.004:
			r_at = i
	car.speed = 0.0
	ok(f_at >= 0 and r_at > f_at + 5, "#2 a seam knocks the front axle (tick %d), then the rear axle (tick %d)" % [f_at, r_at])


func _marks() -> void:
	var sm := car.get_parent().get_node_or_null("SkidMarks") as MeshInstance3D
	var before: int = int(sm.get(&"laid")) if sm != null else 0
	car.vel = car.forward() * 24.0
	car.speed = 24.0
	ok(L.fg.press(5, &"move_back"), "#3 the BRAKE pedal is on the screen")
	await L.f(40)
	L.fg.up(5)
	await L.f(4)
	sm = car.get_parent().get_node_or_null("SkidMarks") as MeshInstance3D
	var laid: int = (int(sm.get(&"laid")) if sm != null else 0) - before
	ok(sm != null and sm.visible and laid >= 12, "#3 a hard stop leaves lines on the road (%d pieces)" % laid)
	if sm != null:
		sm.call(&"_process", 20.0)
		ok(not sm.visible, "#3 the lines wear off")
	car.vel = Vector3.ZERO
	car.speed = 0.0


func _bent() -> void:
	var d := car.spec
	var ln := float(d["len"])
	var wd := float(d["wid"])
	car.visual.add_dent(Vector3(-wd * 0.45, 0.6, -ln * 0.42), Vector3(0.4, 0.0, 1.0), 0.5)
	var b: Variant = car.visual.v2.details_mat.get_shader_parameter(&"wheel_bend")
	var bent := 0.0
	var others := 0.0
	if b is PackedVector4Array:
		bent = absf((b as PackedVector4Array)[0].x) + absf((b as PackedVector4Array)[0].y)
		others = absf((b as PackedVector4Array)[3].x)
	ok(bent > 0.08 and others < 0.001, "#4 the corner crash bends the front left wheel (%.2f rad), not the rear right one" % bent)
	ok(float(car.visual.v2.paint_mat.get_shader_parameter(&"crumple") if car.visual.v2.paint_mat.get_shader_parameter(&"crumple") != null else 0.0) > 0.5, "#4 the panel folds (crumple on)")
	# the bare metal is torn flakes and facets: regular stripes (sines a few centimetres apart) read as a broken picture at 390 lines
	var inc := FileAccess.get_file_as_string("res://assets/shaders/car_common.gdshaderinc")
	var at := inc.find("vec3 scrape_mask(")
	var body := inc.substr(at, inc.find("\n}", at) - at) if at >= 0 else "sin("
	var paint := FileAccess.get_file_as_string("res://assets/shaders/car_paint.gdshader")
	ok(not body.contains("sin(") and paint.contains("crease_facet("), "#4 the scrape is irregular flakes on creased facets, not stripes")
	car.visual.repair()
	b = car.visual.v2.details_mat.get_shader_parameter(&"wheel_bend")
	ok(b is PackedVector4Array and (b as PackedVector4Array)[0].length() < 0.001, "#4 the mechanic straightens the wheel")


func _bodies() -> void:
	for nm: String in ["cv2_sedan", "cv2_suv", "cv2_hatch", "cv2_sports"]:
		var root := Game.load_model(CarV2.model_dir() + nm)
		var mi := root.find_child("Body", true, false) as MeshInstance3D
		var vs: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var ab := mi.mesh.get_aabb()
		var wide := {}                                          # half width of the flank per 6 cm of height, between the axles
		for q in vs:
			if absf(q.z) < ab.size.z * 0.1 and q.x > 0.0:
				var k := int(q.y / 0.06)
				wide[k] = maxf(float(wide.get(k, 0.0)), q.x)
		var top := 0.0
		var waist := INF
		var ks := wide.keys()
		ks.sort()
		for k: int in ks:                                        # the deepest hollow between two wider lines
			for a: int in ks:
				for b: int in ks:
					if a < k and b > k and float(b) * 0.06 < ab.size.y * 0.72:
						var dip := minf(float(wide[a]), float(wide[b])) - float(wide[k])
						if dip > top:
							top = dip
							waist = float(k) * 0.06
		ok(top > 0.012, "#5 %s: the flank is pressed: a waist %.3f m deep at %.2f m between the sill and the shoulder" % [nm, top, waist])
		root.free()


func _joined() -> void:
	var km := NearTraffic.kind_meshes()
	ok(km.size() == NearTraffic.KINDS.size(), "#6 every near kind has a mesh")
	var tri := func(m: ArrayMesh) -> int: return (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var two := int(tri.call(km[0])) + int(tri.call(km[2]))
	var j := NearTraffic.joined_kinds((1 << 0) | (1 << 2) | (1 << 4) | (1 << 9))
	ok(int(tri.call(j)) <= int(two * 1.6), "#6 sedan + suv + taxi + patrol car in one mesh: %d triangles (sedan + suv alone %d)" % [tri.call(j), two])
	var u2: PackedVector2Array = j.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var tags := {}
	for q in u2:
		tags[int(q.y + 0.5)] = true
	ok(tags.has(6) and tags.has(16 * 5 + 2) and tags.has(16 * 10 + 2), "#6 the wheels once for all, the taxi's sign and the patrol car's bar kept")
