extends RefCounted
## WAVE 133 INTERIOR SEAL (agent w133-fixes, owner round 8 item 5: "cars drive straight into that room": the interior space was not closed off from traffic).
## The real main scene as a phone (touch forced, reward cards on, 844x390, tests/touch_audit_lib.gd) and a REAL finger (InputEventScreenTouch through Input.parse_input_event in
## window coordinates): the hero boards by USE and drives by GAS; he walks by the stick. Set-up only (not under test): where he stands, the car parked on the line of a door.
##   1. A walk-in street shop (ShopFronts: one room behind the glass front, built in place): a car and a motorbike driven by GAS straight at its open door never get into the room
##      (the old 1.8 m door let a sedan drive 4.7 m into the shop); the hero on foot still walks in through the same door.
##   2. A walk-in tower (TowerFloors): a motorbike driven at its street door never gets into the building.
##   3. A USE-door room (InteriorGameplay): entered by a finger on ENTER; while he is inside nothing of the street (no car, no traffic or parked car, no train) is drawn in the room or
##      around it, for 24 game seconds, also after the frame-rate governor changes the tier. Old: the street's traffic kept running and a passing car on the boundary road the room
##      stands on was promoted into a real car INSIDE the room (sedan at 1046, 6: 1 run in 2).
##   4. The map: no street lane, kerb bay, outskirts road, road-traffic lane or railway crosses a walk-in tower or a shop room; no road out of the city and no railway crosses the
##      strip the USE-door rooms stand in (it lies on the city's east boundary road: the city is hidden and stands still while a room is open, part 3).
## Fail-first: W133S_OLD=1 tools/test.sh tests/test_interior_seal_w133.gd (Vehicle.DOOR_BLOCK_ON off: no bar across the doors; part 1 fails).
## Run: tools/test.sh tests/test_interior_seal_w133.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit
var p: Player
var vm: VehicleManager


func run(h: Node) -> void:
	A = Audit.new()
	Sfx.muted = true
	var ok := await A.boot(h, "w133s")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	p = Game.player as Player
	vm = Game.vehicles as VehicleManager
	await A.to_root(&"play")
	TestMode.reset_toggles()
	TestMode.god = true                                         # health only: a rammed shop front must not end the run
	Game.set_tier_index(0)
	await A.frames(4)
	var only := OS.get_environment("SEAL_PART")
	if only == "" or only.contains("1"):
		await _shop()
	if only == "" or only.contains("2"):
		await _tower()
	if only == "" or only.contains("3"):
		await _room()
	if only == "" or only.contains("4"):
		_map()
	TestMode.reset_toggles()
	Engine.time_scale = 1.0
	await A.shutdown()


# --- fingers ----------------------------------------------------------------------------------------------------------------------

func _btn_of(action: StringName) -> Vector2:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == action and A.tc.button_visible(b):
			return A.tc._button_center(b)
	return Vector2(-1, -1)


func _label_of(action: StringName) -> String:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == action and A.tc.button_visible(b):
			return A.tc._label_of(b)
	return ""


func _out_of_car() -> void:
	if p.vehicle == null:
		return
	A.release_all_fingers()
	await A.until(func() -> bool: return _btn_of(&"interact").x >= 0.0, 60)
	await A.tap(_btn_of(&"interact"))
	await A.until(func() -> bool: return p.vehicle == null, 120)
	await A.pframes(4)


## A `kind` parked `back` metres out on the line through `door` (outward normal `n`), facing the door; the hero beside it boards by USE and holds GAS for `secs` game seconds.
## Returns the deepest point the vehicle reached as tested by `inside` (true = it got in).
func _ram(kind: StringName, door: Vector3, n: Vector3, back: float, secs: float, inside: Callable) -> Dictionary:
	await _out_of_car()
	if vm.list.size() >= vm.cap():
		for old: Vehicle in vm.list:
			if is_instance_valid(old) and not old.has_meta(&"hold") and old != p.vehicle:
				vm._release(old)
				break
	var at := door + n * back
	var v := vm.spawn_parked(kind, Vector3(at.x, 0.3, at.z), atan2(n.x, n.z))
	if v == null:
		return {"boarded": false, "in": false, "why": "no car"}
	await A.pframes(4)
	var side := v.global_position + v.right() * (float(v.spec["wid"]) * 0.5 + 1.0)
	p.teleport_to(Vector3(side.x, v.global_position.y + 0.4, side.z))
	p.velocity = Vector3.ZERO
	await A.until(func() -> bool: return _label_of(&"interact") == "ENTER", 90)
	await A.tap(_btn_of(&"interact"))
	await A.until(func() -> bool: return p.vehicle == v, 90)
	if p.vehicle != v:
		return {"boarded": false, "in": false, "why": "label %s" % _label_of(&"interact")}
	await A.pframes(10)
	var gas := _btn_of(&"move_forward")
	var got_in := false
	var deepest := v.global_position
	A.finger_down(gas, 1)
	var t := 0.0
	while t < secs:
		await A.pframes(1)
		t += 1.0 / float(Engine.physics_ticks_per_second)
		if inside.call(v.global_position):
			got_in = true
			deepest = v.global_position
	A.finger_up(1)
	await A.pframes(4)
	var res := {"boarded": true, "in": got_in, "at": deepest, "v": v, "why": ""}
	await _out_of_car()
	if is_instance_valid(v) and v in vm.list:
		vm._release(v)
	return res


# --- 1. a walk-in street shop -------------------------------------------------------------------------------------------------------

func _shop() -> void:
	var sf := ShopFronts.instance
	TestLib.check(sf != null and not sf.shops.is_empty(), "the walk-in shops are in the scene (%d)" % (sf.shops.size() if sf != null else 0))
	if sf == null or sf.shops.is_empty():
		return
	var s: Dictionary = sf.nearest_of(&"guns", Game.SPAWN)
	if s.is_empty():
		s = sf.shops[0]
	var n: Vector3 = s["n"]
	var door := ShopFronts.at(s, float(s["sd"]), 0.0, 0.0)
	var room := func(q: Vector3) -> bool:
		var a := ShopFronts.at(s, float(s["s0"]), 0.3, 0.0)
		var b := ShopFronts.at(s, float(s["s1"]), float(s["d"]), 0.0)
		return q.x > minf(a.x, b.x) and q.x < maxf(a.x, b.x) and q.z > minf(a.z, b.z) and q.z < maxf(a.z, b.z)
	p.teleport_to(door + n * 2.0 + Vector3.UP * 0.3)
	await A.until(func() -> bool: return not sf.current().is_empty(), 90)
	TestLib.check(not sf.current().is_empty(), "set-up: the %s shop is open beside the hero" % s["title"])
	var bad: Array[String] = []
	for kind: StringName in [&"sedan", &"bike"]:
		var r := await _ram(kind, door, n, 14.0, 3.5, room)
		if not bool(r["boarded"]):
			bad.append("%s not boarded (%s)" % [kind, r["why"]])
		elif bool(r["in"]):
			bad.append("%s drove into the shop to %s" % [kind, r["at"]])
	TestLib.check(bad.is_empty(), "[old fails] a car and a motorbike driven by GAS straight at the open door of the %s never get into the room (%s)" % [s["title"], ", ".join(bad)])
	# the hero walks in through the same door
	p.teleport_to(door + n * 3.0 + Vector3.UP * 0.3)
	p.yaw = atan2(n.x, n.z)                                     # facing the door (Godot forward is -z: the yaw of -n)
	p.camera_rig.reset_view(p.yaw, -0.1)
	await A.until(func() -> bool: return not sf.current().is_empty(), 60)
	var stick_at := Vector2(A.vp().x * 0.14, A.vp().y * 0.72)
	A.finger_down(stick_at, 3)
	await A.frames(1)
	A.finger_move(stick_at + Vector2(0.0, -40.0), 3)
	var walked := await A.until(func() -> bool: return room.call(p.global_position) and ShopFronts.at(s, float(s["sd"]), 1.5, 0.0).distance_to(Vector3(p.global_position.x, 0.0, p.global_position.z)) < 3.5, 240)
	A.finger_up(3)
	await A.pframes(4)
	TestLib.check(walked, "the hero on foot walks into the shop by the stick through the door the cars cannot pass (hero %s)" % p.global_position)


# --- 2. a walk-in tower -------------------------------------------------------------------------------------------------------------

func _tower() -> void:
	var tf := TowerFloors.instance
	var tw := tf.nearest(Game.SPAWN)
	var door := TowerFloors.door_pos(tw, 0.0)
	var n: Vector3 = tw["n"]
	p.teleport_to(TowerFloors.door_pos(tw, -2.0))
	await A.until(func() -> bool: return TowerFloors.open_lot >= 0, 90)
	var r := await _ram(&"bike", door, n, 12.0, 3.0, func(q: Vector3) -> bool: return TowerFloors.inside(q))
	TestLib.check(bool(r["boarded"]) and not bool(r["in"]), "a motorbike driven by GAS at a walk-in tower's street door never gets into the building (boarded %s, in %s %s)" % [r["boarded"], r["in"], r.get("at", "")])


# --- 3. a USE-door room ---------------------------------------------------------------------------------------------------------------

func _room() -> void:
	await _out_of_car()
	Game.set_tier_index(3)                                      # HIGH: the busiest street around him (the most cars to leak in)
	var doors: Array = Game.world.doors
	var d: Dictionary = {}
	var shop_doors := {}
	if ShopFronts.instance != null:
		for s: Dictionary in ShopFronts.instance.shops:
			shop_doors[int((s["door"] as Dictionary)["id"]) if s["door"] is Dictionary else int(s["door"])] = true
	for dd: Dictionary in doors:                                  # a USE door of the city near the spawn (a busy street), not a walk-in shop's
		if shop_doors.has(int(dd["id"])):
			continue
		if d.is_empty() or (dd["pos"] as Vector3).distance_to(Game.SPAWN) < (d["pos"] as Vector3).distance_to(Game.SPAWN):
			d = dd
	var dp: Vector3 = d["pos"]
	var dn: Vector3 = d["normal"]
	p.teleport_to(dp + dn * 0.6 + Vector3.UP * 0.3)
	await A.until(func() -> bool: return InteriorGameplay.prompt.begins_with("ENTER") and _btn_of(&"interact").x >= 0.0, 120)
	if not InteriorGameplay.prompt.begins_with("ENTER"):
		await A.until(func() -> bool: return _btn_of(&"interact").x >= 0.0, 30)
	await A.tap(_btn_of(&"interact"))
	await A.until(func() -> bool: return InteriorGameplay.active and not InteriorGameplay.instance.is_fading(), 240)
	TestLib.check(InteriorGameplay.active, "a finger on ENTER at the %s door takes the hero into the room (prompt '%s')" % [d.get("type", ""), InteriorGameplay.prompt])
	if not InteriorGameplay.active:
		return
	var b: Rect2 = InteriorGameplay.instance.interior.get("bounds")
	var near := AABB(Vector3(b.position.x - 60.0, -1.0, b.position.y - 60.0), Vector3(b.size.x + 120.0, 12.0, b.size.y + 120.0))
	var seen := {}
	await A.frames(20)
	var placed := false
	var amb: Object = Game.world.get("ambient")
	var pc: ParkedCars = amb.get("parked") if amb != null else null     # set-up: a car stands at the kerb of the city's boundary road the room stands on, right by the hero at the
	if pc != null:                                                      # door (old: a passing street car came by 1 run in 2; the HUD's ENTER test turned it into a real car in the room)
		var hp := p.global_position
		for off: Vector2 in [Vector2(1.4, 0.0), Vector2(-1.4, 0.0), Vector2(0.0, 1.6), Vector2(0.0, -1.6)]:
			if pc._add(hp.x + off.x, hp.z + off.y, 0.0, 0, 1, pc._cell_key(CityLayout.N - 1, CityLayout.N / 2)) >= 0:
				placed = true
				break
	Engine.time_scale = 4.0
	var t := 0.0
	var tier_done := false
	while t < 24.0:
		await A.frames(1)
		t += A.host.get_process_delta_time()
		if t > 12.0 and not tier_done:
			tier_done = true
			Game.set_tier_index(2)                              # the phone's governor steps the tier while he is inside
		for v in vm.list:
			if is_instance_valid(v) and (v as Node3D).is_visible_in_tree() and near.has_point((v as Node3D).global_position):
				seen["vehicle %s at %s (ai %s)" % [v.get("kind"), (v as Node3D).global_position.snapped(Vector3.ONE), v.ai]] = true
		if is_instance_valid(Game.world) and (Game.world as Node3D).is_visible_in_tree():
			for path in ["Ambient", "RailWorld", "BridgeWorld"]:
				var nd := (Game.world as Node).find_child(path, false, false)
				if nd != null and (nd as Node3D).is_visible_in_tree():
					seen["street layer %s drawn" % path] = true
	Engine.time_scale = 1.0
	TestLib.check(placed, "set-up: a street car passes the hero at the room's door")
	TestLib.check(seen.is_empty(), "[old fails] inside the room nothing of the street is drawn in or around it for 24 s (%s)" % str(seen.keys()))
	InteriorGameplay.instance.force_exit(true)
	Game.set_tier_index(0)
	await A.frames(4)


# --- 4. the map ---------------------------------------------------------------------------------------------------------------

func _map() -> void:
	var rects: Array = []
	var tf := TowerFloors.instance
	tf.nearest(Game.SPAWN)
	for tw in tf.towers:
		rects.append([(tw["lot"] as CityLayout.Lot).rect, "tower %d" % (tw["lot"] as CityLayout.Lot).index])
	if ShopFronts.instance != null:
		for s: Dictionary in ShopFronts.instance.shops:
			var a := ShopFronts.at(s, float(s["s0"]), 0.0, 0.0)
			var b := ShopFronts.at(s, float(s["s1"]), float(s["d"]), 0.0)
			rects.append([Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z))), "shop %s" % s["title"]])
	var o := InteriorGameplay.ORIGIN
	rects.append([Rect2(o.x - 17.5, o.z - 20.0, 35.0, 40.0), "room strip"])
	var hits: Array[String] = []
	var add := func(what: String, q: Vector2, grow: float) -> void:
		for r in rects:
			if (r[0] as Rect2).grow(grow).has_point(q):
				var k: String = "%s in %s" % [what, r[1]]
				if not hits.has(k):
					hits.append(k)
	TerrainRoads.ensure()
	for i in TerrainRoads._sp.size():
		var rd: Dictionary = TerrainRoads._roads[TerrainRoads._sr[i]]
		add.call("road %s" % rd["name"], TerrainRoads._sp[i], float(rd.get("w", 8.0)) * 0.5)
	RoadLanes.ensure()
	for rl: Dictionary in RoadLanes.roads:
		for q: Vector2 in (rl["pts"] as PackedVector2Array):
			add.call("traffic lane %s" % rl["name"], q, 2.0)
	RailNet.ensure()
	for q in RailNet._sp:
		add.call("railway", q, 3.0)
	var strip: Array = rects.pop_back()                          # the city's own streets: checked against the buildings; the room strip stands on the city's east boundary road, which is
	for i in CityLayout.N + 1:                                  # hidden AND stood still while a room is open (part 3 drives that): every road centre line of the city +- its two lanes
		var c := CityLayout.road_center(i)
		var k := -CityLayout.HALF
		while k <= CityLayout.HALF:
			for lane in [-CityLayout.LANE, CityLayout.LANE]:
				add.call("street lane", Vector2(c + lane, k), 1.0)
				add.call("street lane", Vector2(k, c + lane), 1.0)
			k += 4.0
	rects.append(strip)
	var amb: Object = Game.world.get("ambient") if Game.world != null else null
	var pc: ParkedCars = amb.get("parked") if amb != null else null
	var bays := 0
	if pc != null:
		for i in CityLayout.N:
			for j in CityLayout.N:
				var key := pc._cell_key(i, j)
				if pc._cells.has(key):
					continue
				pc._gen_cell(i, j)
				for kk in pc.CAP:
					if pc.car_alive(kk):
						var cp := pc.car_position(kk)
						bays += 1
						add.call("kerb car", Vector2(cp.x, cp.z), 1.0)
				pc._free_cell(key)
	TestLib.check(rects.size() > 900 and bays > 1000 and hits.is_empty(), "no lane, kerb bay, road, railway or driveway crosses a walk-in building, a shop room or the room strip (%d places, %d kerb cars; %s)" % [rects.size(), bays, ", ".join(hits.slice(0, 8))])
