extends RefCounted
## w137-vehicles (docs/sprint/audit_w137/vehicles.md), part A: the USE button and the driving buttons on a phone. The real main scene as a phone (Game.force_touch); every press is a
## REAL FINGER on the drawn button (tests/w116_fingers.gd: InputEventScreenTouch / Drag through Input.parse_input_event, window coordinates). Setup (parking a car, the hero's start
## spot) is by hand.
##  #3  test_w137_touch_no_nitro      GAS held and the stick pushed fully to the side: no nitro in the corner; the NITRO button fires it [old fails]
##  #4  test_w137_car_vs_door         beside a kerb car (1 m) with a shop door 2.5 m away, a finger on ENTER boards the car, the door stays shut [old fails]
##  #5  test_w137_enter_own_car       his own car 1 m away and a traffic car passing 0.5 m away: ENTER takes his own car, no HIJACK star [old fails]
##  #11 test_w137_enter_label_matches on a bus roof 3 m above a car the button never says ENTER for nothing; the HUD says GET DOWN TO ENTER [old fails]
##  #12 test_w137_one_use             at a train's roof ladder with a bus 1.5 m away ONE press does ONE thing, the thing its word said [old fails: ENTER shown, the ladder climbed]
##  #19 test_w137_bailout             60 m up in a helicopter the button says BAIL OUT and the hero drops out of it [old fails: LAND FIRST]
##  #1/#11 test_w137_full_cap_enter (checker) every slot of the car cap held by protected cars (his parked ride, mission cars: LOW+ has 2 slots): a finger on ENTER at a kerb car still
##                                boards it, his parked ride gives its slot [a guard on the #1 fix: passes on wave 136, failed on the first #1 fix where the ride could never go]
## W137V_OLD=1: the wave 136 code: every [old fails] check fails. Run: tools/test.sh tests/test_w137_vehicles_a.gd

const TIMEOUT_SECONDS := 240
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	h.get_tree().root.size = Vector2i(1200, 540)
	vm = Game.vehicles as VehicleManager
	p = L.p
	for part: Callable in [_no_nitro, _car_vs_door, _enter_own_car, _label_matches, _bailout, _one_use, _full_cap_enter]:
		_reset()
		await part.call()
		await _leave_now()
	await L.finish()


# --- helpers ---------------------------------------------------------------------------------------------------------------

func _reset() -> void:
	Game.heat = 0.0
	if Wanted.current != null:
		Wanted.current.reset()
	L.fg.up_all()


func _leave_now() -> void:
	L.fg.up_all()
	if p.vehicle != null:
		vm.exit_vehicle()
	if InteriorGameplay.active and InteriorGameplay.instance != null:
		InteriorGameplay.instance.leave(true)
	var rw := RailWorld.instance
	if rw != null and rw.seated:
		rw.stand_up()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	vm.ride = null
	vm._count_fixed()
	await L.f(4)


func _spawn(kind: StringName, at: Vector3, h: float) -> Vehicle:
	vm._fixed_n += 1
	var v := vm.spawn_parked(kind, at, h)
	vm._count_fixed()
	return v


## One finger tap on the button of `action` (finger 6). False when it is not on screen.
func _tap(action: StringName) -> bool:
	if not L.fg.press(6, action):
		return false
	await L.f(3)
	L.fg.up(6)
	await L.f(3)
	return true


func _wait_label(action: StringName, want: String, frames := 60) -> String:
	var got := ""
	for i in frames:
		got = L.fg.button_label(action)
		if got == want:
			return got
		await L.f(1)
	return got


func _hud() -> Node:
	return _find(L.main, "hint_text")


func _find(n: Node, m: String) -> Node:
	if n.has_method(m):
		return n
	for c in n.get_children():
		var r := _find(c, m)
		if r != null:
			return r
	return null


# --- #3 --------------------------------------------------------------------------------------------------------------------------

func _no_nitro() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var car := _spawn(&"sedan", spot + Vector3(0.0, 0.0, -30.0), 0.0)
	TestLib.check(car != null, "[#3] a car on a long street")
	if car == null:
		return
	vm.enter(car)
	await L.f(10)
	L.fg.press(5, &"move_forward")
	await L.secs(1.0)
	L.fg.stick(Vector2(1.0, 0.0))                                     # the left thumb pushed all the way right: a hard turn
	var boosted := 0.0
	for i in 60 * 2:
		await L.host.get_tree().physics_frame
		if car.boosting:
			boosted += 1.0 / 60.0
	L.fg.stick(Vector2.ZERO)
	TestLib.check(boosted == 0.0, "test_w137_touch_no_nitro [#3]: GAS held and the stick fully to the side never fires the nitro (%.2f s of nitro in the corner) [old fails]" % boosted)
	var nitro_on := L.fg.press(7, &"sprint")
	var lbl := L.fg.button_label(&"sprint")
	var fired := 0.0
	for i in 40:
		await L.host.get_tree().physics_frame
		if car.boosting:
			fired += 1.0 / 60.0
	L.fg.up(7)
	L.fg.up(5)
	TestLib.check(nitro_on and lbl == "NITRO" and fired > 0.2, "[#3] a NITRO button is on screen while driving and a finger on it fires the nitro ('%s', %.2f s) [old fails]" % [lbl, fired])
	await L.f(10)


# --- #4 --------------------------------------------------------------------------------------------------------------------------

func _car_vs_door() -> void:
	var ig := InteriorGameplay.instance
	if ig == null:
		TestLib.check(false, "[#4] the interiors run")
		return
	var ds := ig.doors_of(&"weapons", Game.SPAWN)
	TestLib.check(not ds.is_empty(), "[#4] a shop door")
	if ds.is_empty():
		return
	var d: Dictionary = ds[0]
	var front: Vector3 = d["pos"]
	var n: Vector3 = d["normal"]
	n.y = 0.0
	n = n.normalized()
	var along := Vector3(-n.z, 0.0, n.x)
	var stand := front + n * 2.5
	await L.tp(Vector3(stand.x, 0.5, stand.z), atan2(n.x, n.z))
	var hd := atan2(-along.x, -along.z)
	var car := _spawn(&"sedan", stand + n * (1.0 + 1.85 * 0.5), hd)
	TestLib.check(car != null, "[#4] a car parked at the kerb beside the hero")
	if car == null:
		return
	await L.f(30)
	var edge := car.edge_distance(p.global_position)
	var door_d := L.flat(p.global_position, front)
	TestLib.check(edge < 1.4 and door_d < 2.8 and not ig.near_door().is_empty(), "[#4] the hero stands 1 m from the car (%.2f m) and %.1f m from the door (in reach: %s)" % [edge, door_d, not ig.near_door().is_empty()])
	var lbl := await _wait_label(&"interact", "ENTER", 40)
	var tapped := await _tap(&"interact")
	await L.f(30)
	TestLib.check(tapped and lbl == "ENTER", "[#4] the button says ENTER and a finger presses it ('%s')" % lbl)
	TestLib.check(p.vehicle == car and not InteriorGameplay.active and not ig.is_fading(), "test_w137_car_vs_door [#4]: ENTER beside a kerb car boards the car, the door beside it stays shut (in the car %s, inside %s) [old fails]" % [p.vehicle == car, InteriorGameplay.active or ig.is_fading()])
	if InteriorGameplay.active or ig.is_fading():
		for i in 120:
			if not ig.busy:
				break
			await L.f(2)
		ig.leave(true)
		await L.f(10)


# --- #5 --------------------------------------------------------------------------------------------------------------------------

func _enter_own_car() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var own := _spawn(&"sedan", spot + Vector3(-3.0, 0.0, -2.0), 0.0)
	TestLib.check(own != null, "[#5] his car")
	if own == null:
		return
	vm.enter(own)
	await L.f(10)
	vm.exit_vehicle()
	await L.f(10)
	var hp := p.global_position
	var rgt := own.right()
	var side := 1.0 if (hp - own.global_position).dot(rgt) >= 0.0 else -1.0
	var pass_at := hp + rgt * side * (0.5 + 1.85 * 0.5) - own.forward() * 14.0
	var other := _spawn(&"sedan", pass_at, own.heading)
	TestLib.check(other != null, "[#5] a traffic car")
	if other == null:
		return
	other.ai = true
	var pick: Vehicle = null
	var own_edge := 0.0
	var other_edge := 0.0
	for i in 240:
		var f := own.forward()
		other.global_position = Vector3(hp.x, other.global_position.y, hp.z) + rgt * side * (0.5 + 1.85 * 0.5) + f * (2.0 - float(i % 40) * 0.1)   # setup: it rolls past him at 6 m/s, 0.5 m off his side
		other.speed = 6.0
		other.vel = f * 6.0
		await L.host.get_tree().physics_frame
		own_edge = own.edge_distance(p.global_position)
		other_edge = other.edge_distance(p.global_position)
		if other_edge < 0.7 and own_edge < 1.4:
			pick = vm.reach_car(p.global_position) if not VehicleManager.W137 else (vm.reach_query(p.global_position).get("car") as Vehicle)
			break
	TestLib.check(other_edge < 0.7 and own_edge < 1.4, "[#5] his car %.2f m from him, the traffic car passing %.2f m from him" % [own_edge, other_edge])
	TestLib.check(pick == own, "test_w137_enter_own_car [#5]: ENTER picks his own car over the passing traffic car (%s) [old fails]" % ["his own" if pick == own else ("the traffic car" if pick == other else "none")])
	var tapped := L.fg.press(6, &"interact")
	for i in 3:
		other.speed = 6.0
		await L.f(1)
	L.fg.up(6)
	await L.f(10)
	TestLib.check(tapped and p.vehicle == own and Game.heat == 0.0, "[#5] a finger on ENTER boards his own car, no HIJACK star (in %s, heat %.1f)" % ["his car" if p.vehicle == own else ("the traffic car" if p.vehicle == other else "none"), Game.heat])


# --- #11 -------------------------------------------------------------------------------------------------------------------------

func _label_matches() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var bus := _spawn(&"bus", spot + Vector3(0.0, 0.0, -10.0), 0.0)
	var car := _spawn(&"sedan", spot + Vector3(2.5 + 1.25 + 0.95 - 0.4, 0.0, -10.0), 0.0)
	TestLib.check(bus != null and car != null, "[#11] a bus with a car parked beside it")
	if bus == null or car == null:
		return
	await L.f(10)
	await L.place(bus.global_position + Vector3(0.6, float(bus.spec["hgt"]) + 0.2, 0.0), 0.0)            # setup: the hero climbed onto the bus roof
	await L.secs(0.6)
	var h_over := p.global_position.y - car.global_position.y
	var lbl := ""
	var enter_seen := 0
	for i in 30:
		lbl = L.fg.button_label(&"interact")
		if lbl == "ENTER":
			enter_seen += 1
		await L.f(1)
	var tapped := await _tap(&"interact")
	await L.f(20)
	var hud := _hud()
	var hint := str(hud.call(&"hint_text")) if hud != null else ""
	var acted := p.vehicle != null
	TestLib.check(h_over > 2.5, "[#11] the hero stands on the bus roof %.1f m above the car beside it" % h_over)
	TestLib.check(acted or enter_seen == 0, "test_w137_enter_label_matches [#11]: on the bus roof the button never says ENTER for a press that does nothing (ENTER shown %d frames, the press boarded: %s) [old fails]" % [enter_seen, acted])
	TestLib.check(hint.find("GET DOWN TO ENTER") >= 0 or acted, "[#11] the HUD says why: '%s' [old fails]" % hint)
	if acted:
		vm.exit_vehicle()
	await L.tp(spot, 0.0)


# --- #19 -------------------------------------------------------------------------------------------------------------------------

func _bailout() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var heli := _spawn(&"heli", spot + Vector3(0.0, 0.0, -16.0), 0.0)
	TestLib.check(heli != null, "[#19] a helicopter")
	if heli == null:
		return
	vm.enter(heli)
	await L.f(6)
	heli.global_position = Vector3(heli.global_position.x, 60.0, heli.global_position.z)     # setup: flying, 60 m up
	heli.craft.airborne = true
	heli.craft.spool = 1.0
	heli.craft.vy = 0.0
	await L.f(20)
	var lbl := await _wait_label(&"interact", "BAIL OUT", 40)
	var tapped := await _tap(&"interact")
	await L.f(6)
	var out := p.vehicle == null
	var falling := p.global_position.y > 8.0 and p.velocity.y < 0.5
	TestLib.check(tapped and lbl == "BAIL OUT", "[#19] 60 m up the button says BAIL OUT ('%s') [old fails]" % lbl)
	TestLib.check(out and falling, "test_w137_bailout [#19]: a finger on it puts the hero out of the helicopter in the air, falling (out %s, %.0f m up, vy %.1f) [old fails]" % [out, p.global_position.y, p.velocity.y])
	await L.secs(2.0)
	await L.tp(spot, 0.0)


# --- #12 -------------------------------------------------------------------------------------------------------------------------

func _stop_time(tr: Train, stop: int, min_left: float) -> float:
	var rw := RailWorld.instance
	var sch: RailSchedule = rw.schedules[tr.route["id"]]
	var ph := tr.phase
	var t := 0.0
	while t < sch.period:
		var s := sch.at(t, ph)
		if int(s["stop"]) == stop and float(s["dwell_left"]) > min_left:
			return t
		t += 0.5
	return -1.0


func _one_use() -> void:
	var rw := RailWorld.instance
	if rw == null:
		TestLib.check(false, "[#12] the railways run")
		return
	var coast := RailNet.route(&"coast")
	var st: Dictionary = (coast["stations"] as Array)[1]
	var pa := RailNet.point_at(coast, float(st["s"]))
	var plat: Vector3 = pa[0]
	await L.tp(plat + Vector3(0.0, 2.0, 0.0), 0.0)
	rw.ensure_near(plat, 600.0)
	var tr: Train = null
	var t0 := -1.0
	for t in rw.trains:
		if t.route["id"] == &"coast":
			var tt := _stop_time(t, 1, 9.0)
			if tt >= 0.0:
				tr = t
				t0 = tt
				break
	TestLib.check(tr != null, "[#12] a coast line train that stops at %s" % str(st["name"]))
	if tr == null:
		return
	rw.set_clock(t0)
	for i in 240:
		await L.f(1)
		if tr.active and tr.speed() == 0.0:
			break
	var xf := tr.car_xf(1)
	var half := float(tr.cars[1]["len"]) * 0.5
	var lad := xf * Vector3(-2.3 * float(tr.lane_dir()), TrainKit.FLOOR + 0.3, half + 0.2)
	await L.place(lad, 0.0)
	await L.secs(0.6)
	var pr := rw.use_prompt()
	TestLib.check(pr == "CLIMB TO ROOF", "[#12] at the end of a car on the platform side the train offers CLIMB TO ROOF ('%s')" % pr)
	var out_dir := (xf.basis.x * (-2.3 * float(tr.lane_dir()))).normalized()
	out_dir.y = 0.0
	out_dir = out_dir.normalized()
	var fwd := xf.basis.z
	var bus := _spawn(&"bus", p.global_position + out_dir * (1.5 + 1.25), atan2(-fwd.x, -fwd.z))
	TestLib.check(bus != null, "[#12] a bus stands beside the platform")
	if bus == null:
		return
	bus.global_position = p.global_position + out_dir * (1.5 + 1.25)              # setup: right beside him (free_pos would push it along)
	bus.global_position.y = TerrainHeight.height_at(bus.global_position.x, bus.global_position.z) + bus.base_y
	bus.publish_hull(true)
	await L.f(20)
	var edge := bus.edge_distance(p.global_position)
	var lbl := L.fg.button_label(&"interact")
	var tapped := await _tap(&"interact")
	await L.secs(0.8)
	var cu := rw.car_under(p.global_position)
	var on_roof := not cu.is_empty() and float((cu["local"] as Vector3).y) > float((tr.cars[int(cu["i"])]["spec"] as Dictionary)["roof_y"]) - 0.4
	var in_bus := p.vehicle == bus
	TestLib.check(edge < 2.2, "[#12] the bus is %.1f m from the hero" % edge)
	TestLib.check(tapped, "[#12] a finger presses the USE button ('%s')" % lbl)
	TestLib.check(on_roof != in_bus, "test_w137_one_use [#12]: ONE press does ONE thing (on the roof %s, in the bus %s)" % [on_roof, in_bus])
	TestLib.check(on_roof != in_bus and (lbl == "ENTER") == in_bus, "test_w137_one_use [#12]: ... and it is the thing the button said ('%s': on the roof %s, in the bus %s) [old fails]" % [lbl, on_roof, in_bus])
	if in_bus:
		vm.exit_vehicle()
	await L.tp(Vector3(3.0, 0.5, 40.0), 0.0)


# --- #1 / #11 (checker): ENTER with the cap full of protected cars -------------------------------------------------------------------

func _full_cap_enter() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var own := _spawn(&"sedan", spot + Vector3(0.0, 0.0, -14.0), 0.0)
	TestLib.check(own != null, "[#1 full cap] his car")
	if own == null:
		return
	vm.enter(own)
	await L.f(10)
	vm.exit_vehicle()
	await L.f(10)
	var pc := ParkedCars.instance
	var k := -1
	var kd := INF
	if pc != null:
		for i in pc._n:
			if pc._alive[i] != 1:
				continue
			var q := Vector3(pc._x[i], 0.0, pc._z[i])
			var d := Vector2(q.x - spot.x, q.z - spot.z).length()
			if absf(q.x) < CityLayout.HALF - 40.0 and absf(q.z) < CityLayout.HALF - 40.0 and Vector2(q.x - own.global_position.x, q.z - own.global_position.z).length() > 25.0 and d < kd:
				kd = d
				k = i
	TestLib.check(k >= 0 and kd < 400.0, "[#1 full cap] a kerb car of the street %.0f m away (his parked car stays within the 600 m it is kept for)" % kd)
	if k < 0 or kd >= 400.0:
		return
	var kp := Vector3(pc._x[k], 0.5, pc._z[k])
	var kr := Vector3(cos(pc._yaw[k]), 0.0, -sin(pc._yaw[k]))
	var hw: float = NearTraffic.KIND_HW[pc._kind[k]]
	var stood := false
	for side: float in [1.0, -1.0]:
		await L.tp(kp + kr * side * (hw + 0.9), 0.0)
		await L.f(20)
		if pc._alive[k] == 1 and await _wait_label(&"interact", "ENTER", 60) == "ENTER":
			stood = true
			break
	TestLib.check(stood, "[#1 full cap] beside the kerb car the button says ENTER")
	if not stood:
		return
	var n0 := 0
	while vm.list.size() < vm.cap() and n0 < 12:
		var fl := vm.spawn_parked(&"sedan", spot + Vector3(0.0, 0.0, 60.0 + 9.0 * float(n0)), 0.0)
		n0 += 1
		if fl != null:
			fl.set_meta(&"hold", true)                                  # a mission's car: no slot hunt takes it
	var free := 0
	for v in vm.list:
		if v != vm.starter and v != own and not v.has_meta(&"hold") and not v.driver_is_player:
			v.set_meta(&"hold", true)                                   # the street's own cars that became real meanwhile: held too, so that NO ordinary car is left for the slot hunt
	for v in vm.list:
		if not (v == vm.starter or v.has_meta(&"hold") or v == own):
			free += 1
	TestLib.check(vm.list.size() >= vm.cap() and free == 0 and vm.list.has(own), "[#1 full cap] the cap is full of cars no slot hunt may take: the starter, his parked car, mission cars (%d of %d, %d free)" % [vm.list.size(), vm.cap(), free])
	await L.f(12)
	var lbl := L.fg.button_label(&"interact")
	var tapped := await _tap(&"interact")
	await L.f(20)
	var got := p.vehicle as Vehicle
	TestLib.check(tapped and lbl == "ENTER" and got != null and got != own, "test_w137_full_cap_enter [#1 / #11]: with every slot held a finger on ENTER ('%s') at a kerb car still boards it (in a car %s, his old car gave way: %s)" % [lbl, got != null, not vm.list.has(own)])
	for v in vm.list:
		if v.has_meta(&"hold"):
			v.remove_meta(&"hold")
