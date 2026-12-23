extends RefCounted
## WAVE 146 ENTER UNDER PURSUIT (found by the 60-minute first hour, tests/test_w146_first_hour.gd: "ENTER by finger did not seat the hero at the taxi (parked at the kerb),
## button 'ENTER' before the press, heat 5.0"). The real main scene as a phone on LOW, a real finger. Every slot of the car cap is taken by a chasing police car (what a
## wanted level does on a weak phone); the hero stands at a car parked at the kerb and the button says ENTER.
##   E1 set-up holds: the manager is full of patrol cars, a kerb car is in reach, the button on the screen says ENTER
##   E2 [old fails] a finger on ENTER seats the hero in that car (old: the press did nothing: no slot could be freed, the kerb car could not become real)
##   E3 [old fails] exactly one police car gave its slot, the farthest one; the manager is still inside its cap
##   E4 with an ordinary car to recycle no police car is touched (the old path is unchanged)
##   E5 [old fails] every slot is HELD by a street event far away (minute 40 of the same hour): ENTER still seats him, the car goes ONE over the cap, and no more
##      vehicles than the tier's cap stand within 120 m of him
##   E6 with the held cars standing around him nothing goes over the cap (w147: they are set down as parked cars; live traffic set down side by side crashed, blew up and
##      made the count a matter of timing: the wave 146 flake)
## W146E_OLD=1 = the old refusal: E2 and E3 fail.   Run: tools/test.sh tests/test_w146_enter_room.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")


func _kerb_car(L: Lib) -> int:
	var pc := ParkedCars.instance
	var best := -1
	var best_d := 1.0e9
	for i in pc._n:
		if pc.car_alive(i):
			var d := pc.car_position(i).distance_to(L.p.global_position)
			if d < best_d:
				best_d = d
				best = i
	return best


func _fill(mgr: VehicleManager, from: Vector3, police: bool) -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	var k := 0
	while mgr.list.size() < mgr.cap() and k < 40:
		k += 1
		var v := mgr.spawn_parked(&"sedan", from + Vector3(60.0 + 9.0 * float(k), 0.0, 40.0), 0.0)
		if v == null:
			break
		v.patrol = police
		v.chasing = police
		out.append(v)
	return out


func _stand_at(L: Lib, i: int) -> void:
	var pc := ParkedCars.instance
	var at := pc.car_position(i)
	var yaw: float = pc._yaw[i]
	var side := Vector3(cos(yaw), 0.0, -sin(yaw)) * 2.3
	await L.tp(at + side + Vector3(0.0, 0.4, 0.0), 0.0)
	L.p.camera_rig.yaw = atan2(side.x, side.z)                # set-up: the view on the car
	for n in 90:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	var L := Lib.new()
	await L.start(h)
	Game.set_quality(0)
	TestMode.god = true
	var mgr := Game.vehicles as VehicleManager
	var pc := ParkedCars.instance
	await L.tp(Vector3(40.0, 0.5, 60.0), 0.0)
	await L.secs(1.5)
	var i := _kerb_car(L) if pc != null else -1
	if i < 0:
		TestLib.check(false, "E1 a car parked at the kerb near the hero (ParkedCars %s, alive %d)" % [pc != null, pc.alive_count() if pc != null else 0])
		await L.finish()
		return
	# ---- E4 first: an ordinary car can be recycled, no police car is touched
	var plain := _fill(mgr, L.p.global_position, false)
	var cops0 := mgr.enter_made_room
	await _stand_at(L, i)
	await L.press(&"interact")
	await L.f(30)
	var seated_plain := L.p.vehicle != null
	TestLib.check(seated_plain and mgr.enter_made_room == cops0 and mgr.list.size() <= mgr.cap(), "E4 with an ordinary car to recycle a finger on ENTER takes the kerb car and no police car gives way (seated %s, %d of cap %d)" % [seated_plain,
		mgr.list.size(), mgr.cap()])
	if L.p.vehicle != null:
		var mine := L.p.vehicle as Vehicle
		await L.press(&"interact")
		await L.f(30)
		if is_instance_valid(mine) and mgr.list.has(mine):
			mgr._release(mine)
	for v in plain:
		if is_instance_valid(v) and mgr.list.has(v):
			mgr._release(v)
	for v: Vehicle in mgr.list.duplicate():                    # set-up: only police on the street now (the starter goes too: it would be the ordinary car _free_slot keeps)
		if v != mgr.starter:
			mgr._release(v)
	await L.f(6)
	# ---- the pursuit: every free slot is a chasing police car
	await L.tp(Vector3(-60.0, 0.5, -40.0), 0.0)
	await L.secs(1.5)
	i = _kerb_car(L)
	var cops: Array[Vehicle] = []
	Game.heat = 5.0
	await _stand_at(L, i)
	for n in 3:                                                 # set-up: every slot is a chasing police car (the cap grows with the fixed-place vehicles that stream in, so fill it again)
		cops.append_array(_fill(mgr, L.p.global_position, true))
		for v in mgr.list:
			if v != mgr.starter and not v.has_meta(&"hold") and not mgr.keeps(v):
				v.patrol = true
				v.chasing = true
				if not cops.has(v):
					cops.append(v)
		await L.f(2)
	var label: String = L.fg.button_label(&"interact")
	var full := mgr.list.size() >= mgr.cap()
	var all_cops := true
	for v in mgr.list:
		all_cops = all_cops and (v.patrol or v == mgr.starter or v.has_meta(&"hold") or mgr.keeps(v))
	var q: Dictionary = mgr.reach_query(L.p.global_position)
	TestLib.check(i >= 0 and full and all_cops and label == "ENTER" and StringName(q.get("src", &"")) == &"parked",
		"E1 the pursuit: %d of cap %d vehicles, all police (or the starter / a mission car, which no slot hunt takes) %s; the hero stands at a kerb car (%s) and the button says '%s'" % [mgr.list.size(), mgr.cap(), all_cops, str(q.get("kind", "?")), label])
	var far: Vehicle = null
	var far_d := -1.0
	for v in cops:
		var d := v.global_position.distance_to(L.p.global_position)
		if d > far_d:
			far_d = d
			far = v
	var room0 := mgr.enter_made_room
	await L.press(&"interact")
	await L.f(30)
	var car := L.p.vehicle as Vehicle
	TestLib.check(car != null and not car.patrol, "E2 [old fails] a finger on ENTER seats the hero in the kerb car under pursuit (in %s)" % (str(car.kind) if car != null else "nothing: the press did nothing"))
	TestLib.check(mgr.enter_made_room == room0 + 1 and not mgr.list.has(far) and mgr.list.size() <= mgr.cap(), "E3 [old fails] one police car gave its slot (%d), the farthest one (%.0f m away, gone %s); %d of cap %d" % [
		mgr.enter_made_room - room0, far_d, not mgr.list.has(far), mgr.list.size(), mgr.cap()])
	Game.heat = 0.0
	# ---- E5 / E6 every slot is HELD by a street event (hour 1, minute 40: the starter, two rivals' cars 270 m away, three fixed tanks)
	if L.p.vehicle != null:
		var mine2 := L.p.vehicle as Vehicle
		await L.press(&"interact")
		await L.f(30)
		if is_instance_valid(mine2) and mgr.list.has(mine2):
			mgr._release(mine2)
	for v: Vehicle in mgr.list.duplicate():
		if v != mgr.starter:
			mgr._release(v)
	await L.f(6)
	await L.tp(Vector3(120.0, 0.5, -60.0), 0.0)
	await L.secs(1.5)
	i = _kerb_car(L)
	await _stand_at(L, i)
	var held: Array[Vehicle] = []
	for n in 3:
		var k := 0
		while mgr.list.size() < mgr.cap() and k < 40:
			k += 1
			var hv := mgr.spawn_parked(&"sport", L.p.global_position + Vector3(200.0 + 9.0 * float(held.size()), 0.0, 180.0), 0.0)
			if hv == null:
				break
			held.append(hv)
		for v in mgr.list:
			if v != mgr.starter and not mgr.keeps(v):
				v.set_meta(&"hold", true)
		await L.f(2)
	var all_held := mgr.list.size() >= mgr.cap()
	for v in mgr.list:
		all_held = all_held and (v == mgr.starter or v.has_meta(&"hold") or mgr.keeps(v))
	var pool5: Array[String] = []
	for v in mgr.list:
		pool5.append("%s%s%s %.0fm" % [v.kind, " starter" if v == mgr.starter else "", " fixed" if v.has_meta(&"fixed") else "", v.global_position.distance_to(L.p.global_position)])
	print("  E5 pool: ", pool5)
	var label5: String = L.fg.button_label(&"interact")
	var over0 := mgr.enter_over_cap
	var size0 := mgr.list.size()
	await L.press(&"interact")
	await L.f(30)
	var car5 := L.p.vehicle as Vehicle
	var near5 := mgr._near_count(L.p.global_position, VehicleManager.ENTER_OVER_R)
	TestLib.check(all_held and label5 == "ENTER" and car5 != null and mgr.enter_over_cap == over0 + 1 and mgr.list.size() == size0 + 1,
		"E5 [old fails] every slot held by a street event far off (%d of cap %d, button '%s'): a finger on ENTER still seats the hero (in %s), the car goes one over the cap (%d -> %d vehicles)" % [size0, mgr.cap(), label5,
			str(car5.kind) if car5 != null else "nothing: the press did nothing", size0, mgr.list.size()])
	TestLib.check(near5 <= VehicleSpecs.cap_for(Game.quality), "E5 what stands within %.0f m of him is inside the tier's cap: %d vehicles (cap %d): the perf budget's view is not passed" % [VehicleManager.ENTER_OVER_R, near5,
		VehicleSpecs.cap_for(Game.quality)])
	# E6: the same, but the held cars stand AROUND him: no car over the cap (the cap is the budget of what is drawn near him)
	if car5 != null:
		await L.press(&"interact")
		await L.f(30)
		if is_instance_valid(car5) and mgr.list.has(car5):
			mgr._release(car5)
	await L.f(4)
	var k6 := 0
	var wrecks6 := mgr.wreck_count()
	i = _kerb_car(L)
	await _stand_at(L, i)
	for n in 3:
		while mgr.list.size() < mgr.cap():
			var hv2 := mgr.spawn_parked([&"sedan", &"taxi", &"suv", &"wagon"][held.size() % 4], L.p.global_position + Vector3(-30.0 - 7.0 * float(held.size()), 0.0, 24.0), 0.0)
			if hv2 == null:
				break
			held.append(hv2)
		for v in mgr.list:
			if not v.has_meta(&"fixed"):
				if v != mgr.starter and not mgr.keeps(v):
					v.set_meta(&"hold", true)
					if not held.has(v):
						held.append(v)
				k6 += 1
				var at6 := L.p.global_position + Vector3(20.0 + 7.0 * float(k6), 0.0, 20.0)       # set-up: the event's cars (and the starter) stand around him now
				# w147: a car the stream put in the pool before E5 is LIVE traffic (ai, on its lane, at cruise speed). Set down 7 m from the next one it drove back to its
				# lane through its neighbour: both hulls wrecked, the blast lit the cars around them (Vehicle._chain_ignite, up to 1.4 s later) and the pool the check
				# counts depended on the frame the last one blew (the wave 146 scorer saw 2 vehicles where 4 stood: "E6 ... 1 within 120 m, cap 3"). A held car of a
				# street event STANDS: it is set down as a parked car (activate: no driver, no lane, no speed). W147_E6_OLD=1: the old set-up (the new E6 line fails).
				if v == mgr.starter or OS.get_environment("W147_E6_OLD") == "1":
					v.global_position = at6
				else:
					v.activate(at6, 0.0)
					v.publish_hull(true)
		await L.f(2)
	await L.f(4)
	var near6 := mgr._near_count(L.p.global_position, VehicleManager.ENTER_OVER_R)
	var pool6: Array[String] = []
	for v in mgr.list:
		pool6.append("%s%s%s%s %.0fm" % [v.kind, " starter" if v == mgr.starter else "", " hold" if v.has_meta(&"hold") else "", " fixed" if v.has_meta(&"fixed") else "", v.global_position.distance_to(L.p.global_position)])
	print("  E6 pool: ", pool6, " cap ", mgr.cap(), " label ", L.fg.button_label(&"interact"))
	var over1 := mgr.enter_over_cap
	var size1 := mgr.list.size()
	await L.press(&"interact")
	await L.f(30)
	TestLib.check(mgr.wreck_count() == wrecks6, "E6 set-up [the old set-up wrecked its own cars in 3 of 5 runs]: the held cars stand around him, none was wrecked by being set down (%d new wrecks)" % (mgr.wreck_count() - wrecks6))
	TestLib.check(near6 >= VehicleSpecs.cap_for(Game.quality) and mgr.enter_over_cap == over1 and mgr.list.size() == size1, "E6 with the held cars around him (%d within %.0f m, cap %d) no car goes over the cap (%d vehicles before and after)" % [near6,
		VehicleManager.ENTER_OVER_R, VehicleSpecs.cap_for(Game.quality), size1])
	for v in held:
		if is_instance_valid(v):
			v.remove_meta(&"hold")
	L.fg.up_all()
	await L.finish()
