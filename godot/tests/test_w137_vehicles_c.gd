extends RefCounted
## w137-vehicles (docs/sprint/audit_w137/vehicles.md), part C: the street and highway traffic, on the real main scene (the traffic of the test is placed by hand, nothing else spawns).
##  #13 test_w137_vehicle_overlap  two street cars stuck in each other in front of the camera: the one taken out dissolves (no car vanishes in one frame where he looks) [old fails]
##  #14 test_w137_pass_parked      a car parked in a lane: the street cars behind it hoot and drive round it within 20 s, none is removed (the old queue waited for the jam breaker) [old fails]
##  #15 test_w137_crossing         a highway car stops before a level crossing whose barriers are down; a bus with its centre 3 m off the track is hit by the train [old fails]
##  #18 test_w137_hw_crash_moves   at the LOW car cap a highway car rammed at 20 m/s is shoved off its line (it used to snap back: a rubber wall) [old fails]
## W137V_OLD=1: the wave 136 code: every [old fails] check fails. Run: tools/test.sh tests/test_w137_vehicles_c.gd

const TIMEOUT_SECONDS := 260
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player
var nt: NearTraffic
var rt: RoadTraffic


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	vm = Game.vehicles as VehicleManager
	p = L.p
	nt = NearTraffic.instance
	rt = RoadTraffic.instance
	if ParkedCars.instance != null:
		ParkedCars.instance.enabled = false
	for part: Callable in [_overlap_in_view, _pass_parked, _crash_moves, _crossing]:
		await part.call()
		_clear()
		await L.f(4)
	await L.finish()


func _clear() -> void:
	Input.action_release(&"move_forward")
	if p.vehicle != null:
		vm.exit_vehicle()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	vm.ride = null
	vm._count_fixed()
	if nt != null:
		nt.enabled = false
		nt.count = 0
		nt.reset()
	if rt != null:
		rt.enabled = false
		rt.reset()


## One physics frame with no traffic spawning by itself (the test places every car).
func _tick() -> void:
	if nt != null:
		nt._spawn_t = 1e9
	if rt != null:
		rt.count = 0
		rt._respawn_t = 1e9
	await L.host.get_tree().physics_frame


func _street(n: int) -> void:
	nt.enabled = true
	nt.count = n
	nt.reset()
	for i in n:
		nt._alive[i] = 0
		nt._age[i] = 0.0


# --- #13 -----------------------------------------------------------------------------------------------------------------------

func _overlap_in_view() -> void:
	var line := VehicleSpecs.lane_offset(0, 1, CityLayout.LANE)
	var u := 280.0
	await L.tp(Vector3(u, 0.5, -11.8), L.yaw_to(Vector3(u, 0.5, -11.8), Vector3(u, 0.5, line)) + 0.0)
	await L.tp(Vector3(u - 4.0, 0.5, -11.8), L.yaw_to(Vector3(u - 4.0, 0.5, -11.8), Vector3(u + 4.0, 0.5, line)))
	_street(4)
	nt.place(0, 0, 1, line, u + 6.0, 0, 0.01, 1, 0.0)                    # two sedans one inside the other, standing in front of the camera
	nt.place(1, 0, 1, line, u + 7.5, 0, 0.01, 2, 0.0)
	var f0 := nt.fades_in_view
	var gone_hull := [-1, -1]
	var gone_car := [-1, -1]
	var frame := 0
	for i in 60 * 4:
		await _tick()
		frame += 1
		for k in 2:
			var hull := float(TrafficField.describe(TrafficField.NEAR, k)["hl"]) > 0.0 and nt.car_alive(k)
			if gone_hull[k] < 0 and not hull:
				gone_hull[k] = frame
			if gone_car[k] < 0 and not nt.car_alive(k):
				gone_car[k] = frame
	var taken := -1
	for k in 2:
		if gone_hull[k] >= 0:
			taken = k
			break
	TestLib.check(taken >= 0, "[#13] the overlap net takes one of the two stuck cars out")
	if taken < 0:
		return
	var dissolve := (float(gone_car[taken] - gone_hull[taken]) / 60.0) if gone_car[taken] >= 0 else 99.0
	TestLib.check(dissolve >= 0.4 and dissolve < 5.0 and nt.fades_in_view > f0, "test_w137_vehicle_overlap [#13]: the car taken out where the camera looks dissolves over %.2f s instead of vanishing in a frame (%d fades) [old fails]" % [dissolve, nt.fades_in_view - f0])
	_clear()


# --- #14 -----------------------------------------------------------------------------------------------------------------------

func _pass_parked() -> void:
	var line := VehicleSpecs.lane_offset(0, 1, CityLayout.LANE)
	var hero := Vector3(300.0, 0.5, -11.8)
	await L.tp(hero, L.yaw_to(hero, Vector3(290.0, 0.5, line)))
	var parked := vm.spawn_parked(&"sedan", Vector3(292.0, 0.0, line), VehicleSpecs.heading_for(0, 1))
	TestLib.check(parked != null, "[#14] a car parked in the lane (in the street, not on a bay)")
	if parked == null:
		return
	parked.global_position = Vector3(292.0, parked.global_position.y, line)
	parked.publish_hull(true)
	_street(4)
	nt.place(0, 0, 1, line, 258.0, 0, 10.0, 1, 0.6)
	nt.place(1, 0, 1, line, 266.0, 2, 10.0, 3, 0.6)
	var jam0 := nt.jam_breaks
	var ovl0 := nt.overlap_kills
	var p0 := nt.passes
	var h0 := nt.honks
	var past := [false, false]
	var lost := false
	var t := 0.0
	while t < 20.0:
		await _tick()
		t += 1.0 / 60.0
		for k in 2:
			if not nt.car_alive(k):
				lost = true
			elif nt.car_position(k).x > 300.0:
				past[k] = true
		if past[0] and past[1]:
			break
	TestLib.check(nt.honks > h0, "[#14] the first car behind it hoots (%d)" % (nt.honks - h0))
	TestLib.check(past[0] and past[1] and not lost and nt.jam_breaks == jam0 and nt.overlap_kills == ovl0, "test_w137_pass_parked [#14]: both cars behind the parked car drive round it within 20 s (past: %s / %s, %.1f s, %d passes) and none is removed (%d jam breaks, %d overlap kills) [old fails]" % [past[0], past[1], t, nt.passes - p0, nt.jam_breaks - jam0, nt.overlap_kills - ovl0])
	TestLib.check(is_instance_valid(parked) and parked.active and absf(parked.global_position.x - 292.0) < 0.5, "[#14] nothing was shoved: the parked car stands where it was")
	_clear()


# --- #18 -----------------------------------------------------------------------------------------------------------------------

func _crash_moves() -> void:
	RoadLanes.ensure()
	Game.set_quality(0)
	await L.f(4)
	var road := 0
	var s := 520.0
	var lp: Array = RoadLanes.lane_point(road, s, 1)
	var at2: Vector2 = lp[0]
	var f2: Vector2 = lp[1]
	var at := Vector3(at2.x, float(lp[2]), at2.y)
	var side := Vector3(-f2.y, 0.0, f2.x)
	await L.tp(at + side * 12.0 + Vector3(0.0, 1.0, 0.0), atan2(-f2.x, -f2.y))
	var hd := atan2(-f2.x, -f2.y)
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"sedan", at - Vector3(f2.x, 0.0, f2.y) * 30.0, hd)
	vm._count_fixed()
	TestLib.check(car != null, "[#18] the hero's car 30 m behind in the lane")
	if car == null:
		Game.set_quality(1)
		return
	vm.enter(car)
	var k := 0
	var fillers: Array = []
	while vm.list.size() < vm.cap() and k < 12:                              # the car cap is full: the struck road car cannot become a real one
		var filler := vm.spawn_parked(&"sedan", at + side * (40.0 + 6.0 * float(k)), hd)
		if filler == null:
			break
		filler.set_meta(&"hold", true)                                       # held (like a mission car): no slot can be freed for the struck road car
		fillers.append(filler)
		k += 1
	TestLib.check(vm.list.size() >= vm.cap(), "[#18] the LOW car cap is full (%d of %d)" % [vm.list.size(), vm.cap()])
	rt.enabled = true
	rt.reset()
	rt.place(0, road, s, 1, 0, 0.0, 1, 0.0)                                  # a sedan standing in the lane
	await _tick()
	var p0 := rt.car_position(0)
	car.global_position = Vector3(car.global_position.x, at.y + car.base_y, car.global_position.z)
	car.vel = Vector3(f2.x, 0.0, f2.y) * 20.0
	car.speed = 20.0
	Input.action_press(&"move_forward")
	var hit := false
	var moved := 0.0
	for i in 60 * 3:
		await _tick()
		if not rt.car_alive(0):
			break
		var d := car.global_position - rt.car_position(0)
		if Vector2(d.x, d.z).length() < 6.0:
			hit = true
		if hit:
			Input.action_release(&"move_forward")
		var q := rt.car_position(0)
		moved = maxf(moved, Vector2(q.x - p0.x, q.z - p0.z).length())
	Input.action_release(&"move_forward")
	await L.f(30)
	var q2 := rt.car_position(0) if rt.car_alive(0) else p0
	var after := Vector2(q2.x - p0.x, q2.z - p0.z).length()
	TestLib.check(hit, "[#18] the hero's car reaches the standing road car at speed")
	TestLib.check(after > 1.0, "test_w137_hw_crash_moves [#18]: the road car rammed at 20 m/s is shoved %.2f m from its lane spot and stays there for a moment (it was a rubber wall) [old fails]" % after)
	for fv in fillers:
		if is_instance_valid(fv):
			fv.remove_meta(&"hold")
	Game.set_quality(1)
	_clear()


# --- #15 -----------------------------------------------------------------------------------------------------------------------

func _crossing() -> void:
	var rw := RailWorld.instance
	if rw == null:
		TestLib.check(false, "[#15] the railways run")
		return
	var g := rw.gate_of(&"coast", 0)
	TestLib.check(not g.is_empty(), "[#15] the coast line has a level crossing")
	if g.is_empty():
		return
	var c: Dictionary = g["c"]
	var cpos: Vector3 = c["pos"]
	var rd2: Vector2 = c["road_dir"]
	var rail_t := Vector3(rd2.y, 0.0, -rd2.x)
	await L.tp(cpos + Vector3(rd2.y, 0.0, -rd2.x) * 24.0 + Vector3(rd2.x, 0.0, rd2.y) * 14.0 + Vector3(0.0, 1.5, 0.0), 0.0)
	rw.ensure_near(cpos, 500.0)
	var tr := rw.train(&"coast", &"container")
	var sch: RailSchedule = rw.schedules[&"coast"]
	var found := -1.0
	var t := 0.0
	while t < sch.period:
		var st := sch.at(t, tr.phase)
		var gap := absf(float(st["u"]) - float(c["u"])) - tr.length * 0.5
		if float(st["dir"]) * (float(c["u"]) - float(st["u"])) > 0.0 and float(st["v"]) > 5.0 and gap > 90.0 and gap < 125.0:
			found = t
			break
		t += 0.5
	TestLib.check(found >= 0.0, "[#15] the timetable brings the container train to the crossing")
	if found < 0.0:
		return
	rw.set_clock(found - 6.0)
	for i in 60 * 14:
		await _tick()
		if float(g["gate"]) < 0.97:
			break
	TestLib.check(float(g["gate"]) < 0.97, "[#15] the lamps flash and the barriers start down for the train (gate %.2f)" % float(g["gate"]))
	# a highway car comes up to the crossing, a bus stands parked across the track with its centre 3 m off the train's line
	RoadLanes.ensure()
	var rn := RoadLanes.nearest(cpos.x, cpos.z)
	var road := int(rn[0])
	var s0 := float(rn[1])
	var sm := RoadLanes.sample(road, s0)
	var dir := 1
	rt.enabled = true
	rt.reset()
	rt.place(0, road, s0 - float(dir) * 50.0, dir, 0, 12.0, 1, 10.0)
	var x0 := tr.car_xf(0)
	var bz := x0.basis.z.normalized()
	var bx := x0.basis.x.normalized()
	var proj := x0.origin + bz * (cpos - x0.origin).dot(bz)
	var bus_at := proj + bx * 3.0
	vm._fixed_n += 1
	var bus := vm.spawn_parked(&"bus", bus_at, atan2(-rd2.x, -rd2.y))
	vm._count_fixed()
	TestLib.check(bus != null, "[#15] a bus stands on the crossing")
	if bus != null:
		bus.global_position = Vector3(bus_at.x, TerrainHeight.height_at(bus_at.x, bus_at.z) + bus.base_y, bus_at.z)
		bus.publish_hull(true)
	var hp0 := bus.hp if bus != null else 0.0
	var hits0 := tr.hits
	var lpx := (x0.affine_inverse() * bus.global_position).x if bus != null else 0.0
	var closest := -INF
	var closed_front := -INF
	for i in 60 * 16:
		await _tick()
		if rt.car_alive(0):
			var q := rt.car_position(0)
			var along := (Vector2(q.x, q.z) - Vector2(cpos.x, cpos.z)).dot(Vector2(sm[2], sm[3]) * float(dir))
			closest = maxf(closest, along)
			if float(g["gate"]) < 0.5:
				closed_front = maxf(closed_front, along)
		if tr.hits > hits0 and float(g["gate"]) > 0.9:
			break
	var barrier := RailNet.HALF_SEP + 4.4
	var front := closed_front + NearTraffic.KIND_HALF[0]
	TestLib.check(rt.car_alive(0) and closest > -40.0 and front < -barrier + 0.6, "test_w137_crossing [#15]: a highway car stops before the lowered barrier (its nose %.1f m from the crossing while the gate was down, the barrier at %.1f m) [old fails]" % [front, -barrier])
	if bus != null:
		TestLib.check(absf(absf(lpx) - 3.0) < 0.3, "[#15] the bus's centre is %.1f m off the track's centre line" % absf(lpx))
		TestLib.check(tr.hits > hits0 and (bus.hp < hp0 or bus.dead), "test_w137_crossing [#15]: the train hits the bus whose hull stands on the track (%d hits, hp %.0f -> %.0f) [old fails]" % [tr.hits - hits0, hp0, bus.hp])
	_clear()
