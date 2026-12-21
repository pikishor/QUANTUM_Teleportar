extends RefCounted
## w137-world (audit docs/sprint/audit_w137/world.md, findings 5, 7, 12): the street events in the REAL game scene, with their actors.
## The real main scene at the phone's 844x390, the phone HUD, REAL FINGERS (tests/w137_world_lib.gd): the stick walks to the car, ENTER, GAS held; start points by teleport.
## The event clock is stepped by hand (CityEvents.tick) beside the running game.
##   5   STREET RACE: the rivals wait on the grid while the hero stands 45-140 m away for 20 s (they left at once, the 75 s ran from the spawn); standing in the start
##       ring on foot starts nothing; in a car in the ring: GET READY, 3 2 1, GO, the rivals leave; a ring driven through counts; the race ends with RACE WON / RACE LOST
##   7   no street event is scheduled while a contract runs, nor while the hero is up on a floor of a walk-in building; the scheduler works again after
##   12  a hostage on a north-south street stands on the sidewalk and, freed, runs along it (he ran 24 m east: through the facade)
## W137W_OLD=1 = the wave 136 events (this check fails).   Run: tools/test.sh tests/test_world_w137_b.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w137_world_lib.gd")
const CE := preload("res://scripts/world/city_events.gd")
const SPOT := Vector3(12.0, 0.5, 40.0)

var L: Lib
var ev: Node


## Game seconds with the event clock stepped beside the game.
func _run(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await L.secs(0.1)
		ev.tick(0.1, L.p.global_position)
		t += 0.1


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	L.listen()
	print("events: ", "NEW (w137-world)" if WorldW137.on else "OLD (W137W_OLD=1)")
	ev = CE.current
	ev.set_process(false)
	ev.next_spawn = 1.0e9
	await _race()
	_gates()
	await _hostage()
	await L.finish()


func _race() -> void:
	var vm := Game.vehicles as VehicleManager
	await L.tp(SPOT, 0.0)
	ev.events.clear()
	ev._cool.clear()
	for i in 40:                                       # setup: a busy city, the traffic at its cap (no rival came then: a race against nobody)
		if vm.list.size() >= vm.cap() or vm.spawn_traffic(&"sedan", 0, i % 2, 1, -200.0 + 22.0 * i) == null:
			break
	var rc: Dictionary = ev.spawn_near(SPOT, &"race")
	await L.f(4)
	var a: Dictionary = rc["a"]
	var cars: Array = a["ai"]
	TestLib.check(vm.list.size() >= vm.cap() and cars.size() == 3, "with the traffic at its cap (%d cars of %d) the race still has its 3 rivals (%d) [old: none]" % [vm.list.size(), vm.cap(), cars.size()])
	TestLib.check(cars.size() >= 1 and L.heard("STREET RACE") and L.heard("START"), "a street race with %d rival(s), announced with where to go (%s)" % [cars.size(), str(L.said)])
	var at0: Array[Vector3] = []
	for v: Vehicle in cars:
		at0.append(v.global_position)
	await _run(20.0)
	var moved := 0.0
	for i in cars.size():
		if is_instance_valid(cars[i]):
			moved = maxf(moved, Lib.flat((cars[i] as Vehicle).global_position, at0[i]))
	TestLib.check(ev.events.has(rc) and moved < 5.0, "20 s with the hero standing %.0f m away: the rivals wait on the grid (moved %.1f m) [old: gone at 20 m/s]" % [Lib.flat(SPOT, rc["pos"]), moved])
	if not a.has("start"):
		TestLib.check(false, "the race has a start ring [old: none]")
		ev.resolve(int(rc["id"]), false)
		return
	# on foot in the start ring: nothing starts
	var start: Vector3 = a["start"]
	var axis: int = rc["axis"]
	var p0: Vector3 = a["pts"][0]
	var p1: Vector3 = a["pts"][1]
	var dir := 1 if (p1 - p0).dot(Vector3.RIGHT if axis == 0 else Vector3.BACK) > 0.0 else -1
	var lane := -VehicleSpecs.lane_offset(axis, dir, Game.LANE)      # the lane beside the rivals' (a rival that brakes for a light must not stand in his way)
	var seat := start + (Vector3(0.0, 0.0, lane) if axis == 0 else Vector3(lane, 0.0, 0.0))
	var side := (Vector3(0.0, 0.0, signf(lane)) if axis == 0 else Vector3(signf(lane), 0.0, 0.0)) * 3.2
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"sport", seat, VehicleSpecs.heading_for(axis, dir))
	if car != null:
		# w146 CI: a car of a fixed place wears both metas (ArmourSites, Helipads); without them _count_fixed() below counted 0, the cap fell back to the tier's and the next stream pass
		# trimmed the farthest free car of the list to it: on a slow runner that was this one, standing at the hero's feet, and the ENTER prompt never came
		car.set_meta(&"fixed", true)
		car.set_meta(&"hold", true)
	vm._count_fixed()
	TestLib.check(car != null, "a sports car stands in the start ring")
	if car == null:
		return
	await L.tp(car.global_position + side, Lib.yaw_to(car.global_position + side, car.global_position))
	await _run(1.5)
	TestLib.check(a["phase"] == &"wait" and Lib.flat(L.p.global_position, start) < 9.0, "on foot in the start ring nothing starts (%s)" % a["phase"])
	await L.walk(car.global_position, 6.0, 2.6)
	for i in 60:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	await L.tap(&"interact")
	await L.f(20)
	TestLib.check(L.p.vehicle == car, "ENTER by finger seats the hero in it")
	L.said.clear()
	await _run(0.6)
	TestLib.check(a["phase"] == &"count" and L.heard("GET READY") and L.heard("3"), "in a car in the ring the countdown starts (%s, heard %s)" % [a["phase"], str(L.said)])
	await _run(3.2)
	var going := 0
	for v: Vehicle in cars:
		if is_instance_valid(v) and v.ai_cruise > 15.0:
			going += 1
	TestLib.check(a.get("phase", &"") == &"run" and L.heard("GO") and going == cars.size(), "after 3 2 1 it is GO and the rivals leave (%d of %d, heard %s)" % [going, cars.size(), str(L.said)])
	L.said.clear()
	TestLib.check(L.fg.press(5, &"move_forward"), "GAS is on screen")
	var cp := 0
	var t := 0.0
	while t < 45.0 and ev.events.has(rc):
		await _run(0.2)
		t += 0.2
		if rc.has("a"):
			cp = maxi(cp, int(rc["a"]["cp"]))
	L.fg.up(5)
	TestLib.check(cp >= 1 or L.heard("RACE WON"), "GAS held: a ring driven through counts (%d rings)" % cp)
	TestLib.check(not ev.events.has(rc) and (L.heard("RACE WON") or L.heard("RACE LOST")), "the race ends with its result on screen (%s) [old: no word]" % str(L.said))
	await L.tap(&"interact")
	await L.f(20)
	if L.p.vehicle != null:
		vm.exit_vehicle()
	await L.f(4)


func _gates() -> void:
	var m := Game.missions as Missions
	ev.events.clear()
	ev._cool.clear()
	var prev := m.contracts.state
	m.contracts.state = &"active"                      # setup: a contract is running
	ev.next_spawn = 0.0
	for i in 60:
		ev.tick(1.0, SPOT)
	TestLib.check(ev.events.is_empty(), "60 s with a contract running: no street event on top of it (%d) [old: an ambush beside the mission fight]" % ev.events.size())
	m.contracts.state = prev
	ev.reset()
	var tf := TowerFloors.instance
	if tf.towers.is_empty():
		tf._collect()
	var tw: Dictionary = tf.towers[0]
	for t2 in tf.towers:
		if TowerFloors.levels_of(t2["lot"], TowerFloors.top_of(t2)).size() >= 5 and absf((t2["lot"] as CityLayout.Lot).cx) < 300.0 and absf((t2["lot"] as CityLayout.Lot).cz) < 300.0:
			tw = t2
			break
	tf.open(tw)
	var lv := TowerFloors.levels_of(tw["lot"], TowerFloors.top_of(tw))
	var up := TowerFloors.at(tw, TowerFloors.inner_u(tw) * 0.5, TowerFloors.inner_v(tw) * 0.5, lv[3] + 0.1)
	ev.next_spawn = 0.0
	for i in 60:
		ev.tick(1.0, up)
	TestLib.check(TowerFloors.inside(up) and ev.events.is_empty(), "60 s on floor 3 of a walk-in building: no street event below (%d) [old: scheduled]" % ev.events.size())
	tf.close()
	ev.reset()
	ev.next_spawn = 0.0
	var came := false
	for i in 300:                                      # (a try every 25 s; an ambush or a crate drop in the camera's view is put off to the next try)
		ev.tick(1.0, SPOT)
		came = came or not ev.events.is_empty()
	TestLib.check(came, "free again on the street, the scheduler brings an event")
	ev.reset()
	ev.next_spawn = 1.0e9


func _hostage() -> void:
	var city := Game.world as City
	var rs := {}
	for i in 40:
		ev.events.clear()
		ev._cool.clear()
		for e2 in [rs]:
			if not e2.is_empty() and e2.has("a") and is_instance_valid(e2["a"]["civ"]):
				(e2["a"]["civ"] as Node).queue_free()
		rs = ev.spawn_near(SPOT, &"rescue")
		if int(rs["axis"]) == 1:
			break
	TestLib.check(int(rs["axis"]) == 1, "a rescue on a north-south street")
	var civ: Node3D = rs["a"]["civ"]
	var cpos := civ.global_position
	TestLib.check(not CityLayout.on_road(cpos.x, cpos.z) and not city.is_inside_building(cpos + Vector3(0, 1, 0)), "the hostage stands on the sidewalk, not in a lane (%s) [old: the centre line]" % cpos)
	ev.tick(0.1, cpos + Vector3(0.0, 20.0, 0.0))
	TestLib.check(ev.events.has(rs), "20 m above him (a roof) frees nobody [old: it did]")
	await L.tp(cpos + Vector3(0.0, 0.0, 6.0), Lib.yaw_to(cpos + Vector3(0.0, 0.0, 6.0), cpos))
	L.said.clear()
	await L.walk(cpos, 6.0, 2.5)
	await _run(0.3)
	TestLib.check(not ev.events.has(rs) and civ.freed and L.heard("HOSTAGE FREED"), "the stick walks to him: freed, and the screen says so (%s)" % str(L.said))
	var goal: Vector3 = civ.get(&"_goal")
	var d := goal - cpos
	TestLib.check(absf(d.x) < 0.5 and absf(absf(d.z) - 24.0) < 1.0 and not city.is_inside_building(goal + Vector3(0, 1, 0)), "he runs 24 m along the sidewalk (%s) [old: 24 m east, through the facade]" % d)
