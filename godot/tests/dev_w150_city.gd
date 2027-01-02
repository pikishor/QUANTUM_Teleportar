extends RefCounted
## w150-city look bot: the real main scene, the REAL play camera behind the hero (HUD off, the picture grade stays), 844x390. One process takes every view at every hour:
##   districts  <zone>_street / <zone>_face / <zone>_roof for the eight zones   (street: along the sidewalk; face: 9 m from a street wall; roof: from the edge of a tall roof)
##   rail       station_<name> (a train stands at it), train_<kind>_out, train_<kind>_in (from a place inside the car), train_<kind>_cab
## env: W150_OUT dir, W150_TAG, W150_VIEWS=a,b (names or prefixes), W150_HOURS=12,18.7,23, W150_WEATHER=CLEAR
##   tools/w150_city.sh TAG QUALITY OUTDIR
const Districts := preload("res://scripts/world/city_districts.gd")
const ZONES := ["market", "foundry", "slums", "towers", "docks", "amber", "grow", "spires"]
const AT := [Vector2(-160, -160), Vector2(160, -160), Vector2(-160, 160), Vector2(160, 160), Vector2(0, -480), Vector2(480, 0), Vector2(0, 480), Vector2(-480, 0)]
const SETTLE := 16

var _views: Array[Dictionary] = []
var _hours: Array[float] = []
var _i := -1
var _h := 0
var _f := 0
var _boot := 0
var _out := ""
var _tag := ""
var _perf := OS.get_environment("W150_PERF") == "1"


func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _want(n: String) -> bool:
	var only := OS.get_environment("W150_VIEWS")
	if only == "":
		return true
	for o in only.split(","):
		if n == o or n.begins_with(o):
			return true
	return false


func _add(d: Dictionary) -> void:
	if _want(d["name"]):
		_views.append(d)


func _yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


func _build_views() -> void:
	var city := Game.world as City
	for z in ZONES.size():
		var c: Vector2 = AT[z]
		# along the west sidewalk of the road x = c.x, looking north
		var p := Vector3(c.x + 12.5, 0.4, c.y + 34.0)
		_add({"name": "%s_street" % ZONES[z], "pos": p, "yaw": 0.12, "pitch": 0.10})
		# the nearest street wall: from the road, a little oblique
		var best: CityLayout.Lot = null
		var bd := 1.0e9
		var tall: CityLayout.Lot = null
		var ts := -1.0e9
		for lot in city.layout.lots:
			if Districts.zone_at(lot.cx, lot.cz) != z:
				continue
			var d := Vector2(lot.cx, lot.cz).distance_to(c)
			if d < bd and lot.h >= 28.0:
				bd = d
				best = lot
			var s := lot.h - d * 0.25
			if d < 260.0 and s > ts:
				ts = s
				tall = lot
		if best != null:
			var bx := -CityLayout.HALF + (best.block_i + 0.5) * CityLayout.PITCH
			var sx := 1.0 if best.cx > bx else -1.0
			var q := Vector3(best.cx + sx * (best.w * 0.5 + 12.0), 0.4, best.cz + 12.0)
			_add({"name": "%s_face" % ZONES[z], "pos": q, "yaw": _yaw_to(q, Vector3(best.cx + sx * best.w * 0.5, 0.0, best.cz - 1.0)), "pitch": 0.16})
			_add({"name": "%s_door" % ZONES[z], "pos": Vector3(best.cx + sx * (best.w * 0.5 + 4.5), 0.4, best.cz + 5.0), "yaw": _yaw_to(Vector3(4.5 * sx, 0.0, 5.0), Vector3.ZERO), "pitch": 0.05})
		if tall != null:
			var pt: Array = (load("res://scripts/world/building_meshes.gd") as GDScript).call("top_part", city.building_data[tall.index].cls)
			var q2 := Vector3(tall.cx + float(pt[0]) * tall.w + 2.5, tall.h + 0.4, tall.cz)
			_add({"name": "%s_roof" % ZONES[z], "pos": q2, "yaw": PI * 0.5 - 0.5, "pitch": -0.28})
	_rail_views()


func _rail_views() -> void:
	var rw := RailWorld.instance
	if rw == null:
		return
	for t in rw.trains:
		var k := String(t.kind)
		if not (_want("train_%s_out" % k) or _want("train_%s_in" % k) or _want("train_%s_cab" % k) or _want("train_%s_run" % k)):
			continue
		_add({"name": "train_%s_out" % k, "train": t, "mode": "out", "pitch": 0.02})
		_add({"name": "train_%s_cab" % k, "train": t, "mode": "cab", "pitch": 0.0})
		_add({"name": "train_%s_in" % k, "train": t, "mode": "in", "pitch": -0.05})
		_add({"name": "train_%s_run" % k, "train": t, "mode": "run", "pitch": 0.0})
	for r in RailNet.routes():
		for st: Dictionary in r["stations"]:
			_add({"name": "station_%s" % String(st["name"]).to_lower().replace(" ", "_"), "route": r, "station": st, "pitch": 0.02})


func _place(v: Dictionary) -> void:
	var p := Game.player as Player
	var city := Game.world as City
	var pos: Vector3 = v.get("pos", Vector3.INF)
	var yaw: float = v.get("yaw", 0.0)
	var rw := RailWorld.instance
	if v.has("station"):
		var r: Dictionary = v["route"]
		var st: Dictionary = v["station"]
		for t in rw.trains:                                  # a clock at which a train of the line stands here
			if t.route["id"] != r["id"]:
				continue
			var done := false
			for k in 3000:
				var s: Dictionary = t.sched.at(float(k), t.phase)
				if int(s["stop"]) >= 0 and t.sched.names[int(s["stop"])] == String(st["name"]) and float(s["dwell_left"]) > 4.0:
					rw.set_clock(float(k))
					done = true
					break
			if done:
				break
		var pa := RailNet.point_at(r, float(st["s"]) - 26.0)
		var tt := Vector3((pa[1] as Vector3).x, 0.0, (pa[1] as Vector3).z).normalized()
		pos = (pa[0] as Vector3) + RailNet.right_of(tt) * (RailNet.HALF_SEP * float(pa[2]) + 4.6) + Vector3(0.0, RailNet.PLATFORM_Y + 0.4, 0.0)
		yaw = atan2(-tt.x, -tt.z) + 0.16
		rw.ensure_near(pos)
	elif v.has("train"):
		var t2: Train = v["train"]
		var mode: String = v["mode"]
		for k in 3000:
			var s2: Dictionary = t2.sched.at(float(k), t2.phase)
			if mode == "run":
				if float(s2["v"]) > 14.0 and RailNet.mode_at(t2.route, float(s2["u"])) == RailNet.MODE_GROUND or (k > 2500 and float(s2["v"]) > 10.0):
					rw.set_clock(float(k))
					break
			elif int(s2["stop"]) >= 0 and float(s2["dwell_left"]) > 6.0:
				rw.set_clock(float(k))
				break
		var i := 0
		for k in t2.cars.size():
			if bool((t2.cars[k]["spec"] as Dictionary)["hollow"]):
				i = k
				if k > 0:
					break
		if mode == "cab":
			i = 0
		var xf := t2.car_xf(i)
		rw.ensure_near(xf.origin)
		t2.set_active(true)
		t2.place()
		match mode:
			"out", "run", "cab":
				var c0 := t2.car_xf(0)
				var ahead := -c0.basis.z
				pos = c0.origin + c0.basis.x * 5.2 + ahead * (float(t2.cars[0]["len"]) * 0.5 + (3.0 if mode != "cab" else -1.5)) + Vector3(0.0, 1.2, 0.0)
				yaw = _yaw_to(pos, c0.origin - ahead * (6.0 if mode != "cab" else -6.0))
			"in":
				pos = xf * Vector3(0.0, TrainKit.FLOOR + 0.1, float(t2.cars[i]["len"]) * 0.5 - 2.2)
				yaw = atan2(xf.basis.z.x, xf.basis.z.z)
	p.teleport_to(pos)
	if p.global_position.distance_to(pos) > 6.0:                 # an underground station: teleport_to puts the hero on the hill above it
		p.global_position = pos
		p.velocity = Vector3.ZERO
		p._snap_interpolation()
	p.camera_rig.reset_view(yaw, float(v["pitch"]))
	city.update_colliders(pos)


func step(_t: float, _d: float) -> bool:
	var p := Game.player as Player
	if p == null or Game.world == null or not (Game.world as Node).is_inside_tree():
		return false
	_boot += 1
	if _boot == 1:
		_out = _env("W150_OUT", "/tmp")
		_tag = _env("W150_TAG", "x")
		for h in _env("W150_HOURS", "12").split(","):
			_hours.append(h.to_float())
	if _boot < 40:
		return false
	p.hp = p.max_hp
	TestMode.god = true
	for n in Game.world.get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n.get_script() == null or not String((n.get_script() as Script).resource_path).ends_with("atmosphere_post.gd"):
			(n as CanvasLayer).visible = false
	if Encounters.current != null:
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()
	if _i < 0:
		TestMode.set_weather(_env("W150_WEATHER", "CLEAR"))
		_build_views()
		_i = 0
		_f = 0
		(Game.world as City).day_night.set_hour(_hours[0])
	if _i >= _views.size():
		_i = 0
		_h += 1
		if _h >= _hours.size():
			return true
		(Game.world as City).day_night.set_hour(_hours[_h])
	var v := _views[_i]
	_f += 1
	if _f == 1:
		_place(v)
	if String(v.get("mode", "")) in ["in", "out", "cab"] or v.has("station"):
		RailWorld.instance.clock -= _d                       # the train stands while the picture is taken
	if _f < SETTLE:
		return false
	var file := "%s/%s_%s_h%02d.png" % [_out, _tag, v["name"], int(_hours[_h])]
	p.get_viewport().get_texture().get_image().save_png(file)
	var s := PerfProbe.snapshot(p.get_viewport())
	print("W150SHOT %s pos=%s draws=%d prims=%d" % [file, str(p.global_position.snapped(Vector3.ONE * 0.1)), s["total_draws"], s["total_prims"]])
	_f = 0
	_i += 1
	return false
