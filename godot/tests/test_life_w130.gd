extends RefCounted
## WAVE 130 WORLD LIFE DENSITY (w130-life; owner round 7: "small silly errors. Are you even checking"). The real main scene, the phone HUD, REAL FINGERS (tests/w116_fingers.gd:
## InputEventScreenTouch / Drag through Input.parse_input_event in window coordinates), reward cards on (CrateReveal._quiet = 0), Game.force_touch, 844 x 390.
## Start points are set by teleport (setup only); every move is the left thumb on the stick, every turn of the view the right thumb.
##   airport   the hero walks the apron past the gates by the stick: ground crew and travellers stand at their posts (the field was empty), nobody on the taxiway or the runway,
##             no glowing city creature over the airfield (28 were within 120 m)
##   army base walking along the vehicle row: soldiers in front of it and at the gate
##   animals   around the airfield and the army base: no livestock away from farms and towns (sheep grazed by the runway), no zebra near people (zebras by the army base)
##   country   out in the fields: wild animals, and no glowing city creature (9 followed the hero out of the city)
##   drawn     the people outside the city (army base, the farthest town) lie inside the crowd MultiMesh's cull box (it was the city: they were never drawn)
##   (the bus check is tests/test_life_w130_b.gd: the runner gives one file 140 s)
## W130_OLD=1 switches the w130-life changes off (LifeW130.on): every check marked [old fails] fails (animals by chance).
## Run: tools/test.sh tests/test_life_w130.gd

const TIMEOUT_SECONDS := 300
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


func run(h: Node) -> void:
	LifeW130.on = OS.get_environment("W130_OLD") != "1"
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	var only := OS.get_environment("W130_ONLY")             # (development: one part)
	if only == "" or only == "airport":
		await _airport()
		await _army_base()
	if only == "" or only == "animals":
		_animals()
	if only == "" or only == "country":
		await _country()
	if only == "" or only == "town":
		await _town()
	await L.finish()
	LifeW130.on = true


func _amb() -> Node:
	var w := Game.world as City
	return w.ambient if w != null else null


func _at(lx: float, lz: float) -> Vector3:
	var w := Airport.to_world(Vector3(lx, 0.0, lz))
	w.y = TerrainHeight.height_at(w.x, w.z) + 0.3
	return w


## City creatures (AmbientFauna) alive within `r` of `pos`, and how many of them are over the airfield (the pad and 40 m around it) within `r`.
func _city_fauna(pos: Vector3, r: float) -> Vector2i:
	var f = _amb().fauna
	var n := 0
	var pad := 0
	for i in f.count:
		if f.active[i] != 0:
			var q: Vector3 = f.pos[i]
			if Lib.flat(q, pos) < r:
				n += 1
			if Airport.inside(q.x, q.z, 40.0) and Lib.flat(q, pos) < r:
				pad += 1
	return Vector2i(n, pad)


## Walk by the stick through `pts`, sampling people every 0.5 s. Returns {max_near, on_strip, fauna, fauna_pad}.
func _walk_count(pts: Array, near_r: float) -> Dictionary:
	var cr = _amb().crowd
	var out := {"max_near": 0, "on_strip": 0, "fauna": 0, "fauna_pad": 0}
	for q: Vector3 in pts:
		L.fg.stick(Vector2(0.0, -0.8))
		var t := 0.0
		while t < 14.0 and Lib.flat(L.p.global_position, q) > 3.0:
			await L.secs(0.5)
			t += 0.5
			var gp := L.p.global_position
			var err := wrapf(Lib.yaw_to(gp, q) - L.p.camera_rig.yaw, -PI, PI)
			if absf(err) > 0.2:
				L.fg.look(-err * 160.0, 0.0, 3)
			var n := 0
			for i in cr.count:
				if not cr.is_alive(i):
					continue
				var pp: Vector3 = cr.person_position(i)
				if Lib.flat(pp, gp) < near_r:
					n += 1
				if Airport.inside(pp.x, pp.z) and (Airport.FRAME.affine_inverse() * pp).x > Airport.TAXI_X - Airport.TAXI_W * 0.5:
					out["on_strip"] += 1
			out["max_near"] = maxi(out["max_near"], n)
			var cf := _city_fauna(gp, 120.0)
			out["fauna"] = maxi(out["fauna"], cf.x)
			out["fauna_pad"] = maxi(out["fauna_pad"], cf.y)
		L.fg.stick(Vector2.ZERO)
	await L.f(3)
	return out


# --- airport ---------------------------------------------------------------------------------------------------------------

func _airport() -> void:
	var start := _at(1142.0, -745.0)
	await L.tp(start, Lib.yaw_to(start, _at(1142.0, -700.0)))
	await L.secs(1.0)
	var r := await _walk_count([_at(1142.0, -700.0), _at(1142.0, -650.0), _at(1142.0, -600.0)], 40.0)
	print("  airport: people within 40 m at most %d, on the taxiway/runway %d, city creatures within 120 m %d (over the pad %d), field folk served %d" % [r["max_near"], r["on_strip"], r["fauna"], r["fauna_pad"], _amb().field_folk.served])
	TestLib.check(r["max_near"] >= 5, "[old fails] walking the apron past the gates: ground crew and travellers stand at their posts (%d within 40 m)" % r["max_near"])
	TestLib.check(r["on_strip"] == 0, "nobody stands on the taxiway or the runway (%d samples)" % r["on_strip"])
	TestLib.check(r["fauna_pad"] == 0, "[old fails] no glowing city creature over the airfield (%d over it within 120 m; %d over the city's edge roofs)" % [r["fauna_pad"], r["fauna"]])


# --- army base -------------------------------------------------------------------------------------------------------------

func _army_base() -> void:
	var b := TankRoster.BASE_LOCAL
	var start := _at(b.x - 13.0, b.z - 20.0)
	var goal := _at(b.x - 13.0, b.z + TankRoster.BASE_DZ * 5.0)
	await L.tp(start, Lib.yaw_to(start, goal))
	await L.secs(1.0)
	var r := await _walk_count([goal], 25.0)
	print("  army base: people within 25 m at most %d" % r["max_near"])
	TestLib.check(r["max_near"] >= 3, "[old fails] walking along the army base row: soldiers in front of it and at the gate (%d within 25 m)" % r["max_near"])
	var out := _undrawn(L.p.global_position, 40.0)
	TestLib.check(out.x > 0 and out.y == 0, "[old fails] ... and the crowd's draw box holds them: %d people near, %d outside the box (never drawn)" % [out.x, out.y])


## People within `r` of `pos` and how many of them lie outside the cull box of the crowd's MultiMesh nodes (the engine never draws those).
func _undrawn(pos: Vector3, r: float) -> Vector2i:
	var amb = _amb()
	var cr = amb.crowd
	var n := 0
	var bad := 0
	for i in cr.count:
		if not cr.is_alive(i):
			continue
		var pp: Vector3 = cr.person_position(i)
		if Lib.flat(pp, pos) > r:
			continue
		n += 1
		for node: GeometryInstance3D in amb._crowd_nodes:
			if node.name == "AmbientCrowd" and not node.custom_aabb.has_point(pp + Vector3(0.0, 0.9, 0.0)):
				bad += 1
	return Vector2i(n, bad)


# --- a town of the outskirts --------------------------------------------------------------------------------------------------

func _town() -> void:
	for i in 600:
		if TerrainRoads.built:
			break
		await L.f(2)
	var best := {}
	for e: Dictionary in SettlementFolk.entries():
		var q: Vector3 = e["pos"]
		if best.is_empty() or maxf(absf(q.x), absf(q.z)) > maxf(absf((best["pos"] as Vector3).x), absf((best["pos"] as Vector3).z)):
			best = e
	var c: Vector3 = best["pos"]
	var f: Vector2 = best["face"]
	var start := c + Vector3(f.x, 0.0, f.y) * 14.0
	start.y = TerrainHeight.height_at(start.x, start.z) + 0.3
	await L.tp(start, Lib.yaw_to(start, c))
	await L.secs(1.0)
	var r := await _walk_count([c + Vector3(f.x, 0.0, f.y) * 4.0], 30.0)
	var out := _undrawn(L.p.global_position, 40.0)
	print("  town %s at %s: people within 30 m at most %d; %d near, %d outside the crowd's draw box" % [best["town"], c.snapped(Vector3.ONE), r["max_near"], out.x, out.y])
	TestLib.check(out.x > 0 and out.y == 0, "[old fails] the folk of the town at the world's edge are drawn: %d near, %d outside the crowd's draw box" % [out.x, out.y])


# --- animals ---------------------------------------------------------------------------------------------------------------

func _animals() -> void:
	var ww := WildlifeWorld.instance
	TestLib.check(ww != null and ww.enabled, "wildlife is on")
	if ww == null or not ww.enabled:
		return
	var bad: Array[String] = []
	var seen := {}
	for at: Vector3 in [_at(1170.0, -640.0), _at(TankRoster.BASE_LOCAL.x - 10.0, TankRoster.BASE_LOCAL.z + 30.0)]:
		ww.clear()
		ww.settle(at, 40)                                       # the neighbourhood the hero walks into, built at once (the director's own spawns)
		ww.force_active = false
		for c in ww.census(at, 450.0):
			seen[String(c.id)] = int(seen.get(String(c.id), 0)) + 1
			var x := c.position.x
			var z := c.position.z
			if c.id in [&"sheep", &"cow", &"horse"] and ww._farm_k(c.position) <= 0.0 and not LifeW130._settled(x, z, 200.0):
				bad.append("%s at (%d, %d)" % [c.id, int(x), int(z)])
			if c.id == &"zebra" and LifeW130._settled(x, z, 250.0):
				bad.append("zebra at (%d, %d)" % [int(x), int(z)])
			if Airport.inside(x, z):
				bad.append("%s on the airfield at (%d, %d)" % [c.id, int(x), int(z)])
	ww.clear()
	print("  animals by the airfield and the army base: %s; wrong: %s" % [seen, bad.slice(0, 6)])
	TestLib.check(not seen.is_empty(), "animals live around the airfield (%s)" % [seen])
	TestLib.check(bad.is_empty(), "[old fails] no livestock away from farms and towns, no zebra near people, nothing on the field (%d wrong: %s)" % [bad.size(), bad.slice(0, 6)])


# --- country ---------------------------------------------------------------------------------------------------------------

func _country() -> void:
	var start := Vector3(-1250.0, 0.0, 250.0)
	start.y = TerrainHeight.height_at(start.x, start.z) + 0.3
	var goal := Vector3(-1250.0, 0.0, 200.0)
	goal.y = TerrainHeight.height_at(goal.x, goal.z)
	await L.tp(start, Lib.yaw_to(start, goal))
	await L.secs(1.0)
	var r := await _walk_count([goal], 40.0)
	var wild := WildlifeWorld.instance.census(L.p.global_position, 160.0).size() if WildlifeWorld.instance != null else 0
	print("  country: city creatures within 120 m at most %d, wild animals within 160 m %d" % [r["fauna"], wild])
	TestLib.check(r["fauna"] == 0, "[old fails] out in the fields no glowing city creature follows the hero (%d within 120 m)" % r["fauna"])
	TestLib.check(wild > 0, "wild animals in the fields (%d within 160 m)" % wild)


