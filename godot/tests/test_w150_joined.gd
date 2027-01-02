extends RefCounted
## WAVE 150 INTEGRATION: the four parts work together. Fails on the plain merge (git show <merge>:...): there, a hole shot in one USE room hung in every room of the city, a lamp shot out in one tower was
## out in all of them and forgotten at the next start, a broken pane stood on a 2.6 m grid of its own over the piers, smoke and flames went through ceilings, trains and fires were not felt, and ULTRA
## drew HIGH's fire and damage.
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	var was_disk := DamageLedger.disk
	DamageLedger.forget()
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	# --- 1. USE rooms: what is shot in one is in that one
	var ig := InteriorGameplay.instance
	var doors := ig.doors()
	var a: Dictionary = doors[0]
	var b: Dictionary = {}
	for d in doors:
		if d["type"] != a["type"]:
			b = d
			break
	ig.enter(a, true)
	await L.f(3)
	var at: Vector3 = ig.interior.get("door_pos") + Vector3(1.0, 1.4, 0.0)
	DamageLedger.add(DamageLedger.C_BREACH, 8, Transform3D(Basis.from_scale(Vector3.ONE * 2.0), at), Color.WHITE, 0.4)
	TestLib.check(DamageLedger.near(at, 5.0).size() == 1, "a hole in the wall of %s" % a["type"])
	ig.leave(true)
	await L.f(3)
	TestLib.check(DamageLedger.near(at, 5.0).is_empty(), "outside, the hole does not hang over the street")
	ig.enter(b, true)
	await L.f(3)
	TestLib.check(DamageLedger.near(at, 5.0).is_empty(), "nor in the next room (%s)" % b["type"])
	ig.leave(true)
	await L.f(3)
	# --- 2. a walk-in tower keeps what was smashed in it, and only there
	var tf := TowerFloors.instance
	tf.towers.clear()
	tf._collect()
	var tw := tf.nearest(Game.SPAWN, TowerFloors.MIN_H, &"office")
	var other: Dictionary = {}
	for t: Dictionary in tf.towers:
		if t["kind"] == &"office" and (t["lot"] as CityLayout.Lot).index != (tw["lot"] as CityLayout.Lot).index:
			other = t
			break
	await L.tp(TowerFloors.door_pos(tw, 3.0), 0.0)
	tf.open(tw)
	await L.tp(TowerFloors.door_pos(tw, -2.5), 0.0)
	await L.secs(0.6)
	var lamp := TowerFloors.at(tw, 8.0, TowerFloors.SHAFT_W + 2.0, tf._levels[1] - TowerFloors.SLAB - 0.05)
	TestLib.check(tf.damage_at(lamp) and tf._dead.size() == 1, "a lamp is shot out")
	# --- 3. fire in that building stops at its ceiling
	var spot := TowerFloors.door_pos(tw, -4.0)
	FireFx.feed(&"room", spot, 1.0, 20.0)
	FireFx.feed(&"street", TowerFloors.door_pos(tw, 9.0), 1.0, 20.0)
	var src: Dictionary = FireFx.instance.sources if FireFx.instance != null else {}
	var c_in := float((src.get(&"room", {}) as Dictionary).get("ceil", 1000.0))
	var c_out := float((src.get(&"street", {}) as Dictionary).get("ceil", 0.0))
	TestLib.check(c_in > 2.0 and c_in < 7.0 and c_out > 100.0, "a fire in a room knows its ceiling (%.1f m), one in the street has the sky" % c_in)
	TestLib.check(_has(FireFx, &"heat_at") and Haptics.has(&"fire") and float((FireFx as Script).call(&"heat_at", spot)) > 0.1, "the heat of a fire beside the hero can be felt")
	FireFx.clear_all()
	tf.open(other)
	TestLib.check(tf._dead.is_empty(), "the same lamp of another building still burns")
	# --- 4. saved and read again
	DamageLedger.disk = true
	DamageLedger.save_now()
	DamageLedger.forget()
	DamageLedger.load_now()
	DamageLedger.disk = was_disk
	tf.open(tw)
	TestLib.check(tf._dead.size() == 1, "after a restart the lamp is still out")
	ig.enter(a, true)
	await L.f(2)
	TestLib.check(DamageLedger.near(at, 5.0).size() == 1, "after a restart the hole is still in its room")
	ig.leave(true)
	tf.open(tw)
	DamageKeeper.repair_city()
	TestLib.check(tf._dead.is_empty() and DamageLedger.near(at, 5.0).is_empty(), "REPAIR CITY mends the rooms too")
	tf.close()
	ProfileFiles.remove([DamageLedger.SAVE] as Array[String])
	# --- 5. a broken pane is a pane of the real facade: on its grid, sunk as deep as its glass
	var city := Game.world as City
	var seen := 0
	var right := 0
	var sunk := 0
	for i in city.building_data.size():
		var lot: CityLayout.Lot = city.building_data[i].lot
		if seen >= 12 or absf(lot.cx) > 150.0 or absf(lot.cz) > 150.0 or lot.h < 14.0:
			continue
		for y: float in [8.0, 11.5]:
			var hit := Vector3(lot.cx + 1.7, y, lot.cz + lot.d * 0.5)
			var w: Dictionary = (FacadeRelief as Script).call(&"window_at", hit, Vector3.BACK) if _has(FacadeRelief, &"window_at") else {}
			if w.is_empty():
				continue
			seen += 1
			var st: Dictionary = preload("res://scripts/world/arch_styles.gd").TABLE[city.building_data[i].arch]
			var c: Vector3 = w["c"]
			if absf(c.y - y) < 2.6 and absf(c.x - hit.x) < float(st["col"]) * 1.5 and is_equal_approx(float(w["deep"]), float(st["deep"])) and float(w["w"]) > 0.5:
				right += 1
			FX.marks.callv(&"window_broken", [c, Vector3.BACK, w["w"], w["h"], 0.8, Color.WHITE, BlastMarks.LIFE_STRUCT, float(w["deep"])])
			var near := DamageLedger.near(c, 0.3)
			if not near.is_empty() and (near[0]["x"] as Transform3D).basis.z.length() > 1.05:
				sunk += 1
	TestLib.check(seen >= 8 and right == seen and sunk == seen, "broken panes lie in the real windows (%d of %d, %d sunk)" % [right, seen, sunk])
	# --- 6. a passing train shakes the ground
	var shook := 0.0
	if Haptics.has(&"train_pass") and RailWorld.instance != null:
		for k in 20:
			RailWorld.instance.set_clock(RailWorld.instance.clock + 7.0)
			if RailWorld.instance.trains.any(func(t: Train) -> bool: return t.speed() > 8.0):
				break
		for t in RailWorld.instance.trains:
			if t.speed() > 4.0:
				t.set_active(true)
				t.place()
				shook = maxf(shook, float((HapticSense as Script).call(&"train_near", (t.cars[0]["root"] as Node3D).global_position + Vector3(5.0, 0.0, 0.0))))
	TestLib.check(shook > 0.2, "a train that goes by is felt (%.2f)" % shook)
	# --- 6b. who steps into a standing train is not left waiting for its timetable
	var rw := RailWorld.instance
	var reg: Train = null
	for t in rw.trains:
		if t.kind == &"regional":
			reg = t
	for k in 900:
		if int(reg.state["stop"]) >= 0 and float(reg.state["dwell_left"]) > 25.0:
			break
		rw.set_clock(rw.clock + 1.0)
	var was := float(reg.state["dwell_left"])
	L.p.teleport_to(reg.car_xf(1).origin + Vector3(0.0, 1.3, 0.0))
	await L.secs(4.0)
	TestLib.check(rw.riding(L.p.global_position) and was - float(reg.state["dwell_left"]) > 12.0, "aboard, the stop passes quickly (%.0f s left, was %.0f)" % [float(reg.state["dwell_left"]), was])
	var small := 1.0 if not _has(InteriorPeople, &"indoor_size") else float((InteriorPeople as Script).call(&"indoor_size", 3.8 / 6.0))
	TestLib.check(small * 2.9 < 2.5, "the tallest people fit under a ceiling")
	var folk := InteriorPeople.new()
	h.add_child(folk)
	folk.global_position = Vector3(0.0, 0.0, 0.0)
	folk.patrons.append({"pos": Vector3(300.0, 0.0, 0.0), "yaw": 0.0, "mode": &"talk", "seed": 0.3, "size": 1.0, "t": 0.0, "scared": 0.0})
	Game.exploded.emit(Vector3(306.0, 0.0, 0.0), 4.0)
	TestLib.check(folk.scared_count() == 1, "people in a room duck when something blows up")
	folk.queue_free()
	# --- 6c. a wreck that stays does not stop a job's convoy
	var vm := Game.vehicles as VehicleManager
	var spot2 := Vector3(-30.0, 0.0, 60.0)
	DamageLedger.add_wreck(spot2, 0.0, &"sedan")
	var kp := DamageKeeper.current
	kp.refresh(spot2 + Vector3(0.0, 3.0, 20.0))
	var hull := 0
	for hk in kp.husks:
		if hk.global_position.distance_to(spot2) < 2.0:
			for bd in hk.find_children("*", "StaticBody3D", false, false):
				hull = (bd as StaticBody3D).collision_layer
	while vm.list.size() >= vm.cap():
		vm._release(vm.list[0])
	var truck: Vehicle = vm.spawn_parked(&"van", spot2 + Vector3(0.0, 0.0, 25.0), 0.0)
	truck.scripted = true
	if kp.has_method(&"_yield_to_jobs"):
		kp.call(&"_yield_to_jobs")
	var after := -1
	for hk in kp.husks:
		if hk.global_position.distance_to(spot2) < 2.0:
			for bd in hk.find_children("*", "StaticBody3D", false, false):
				after = (bd as StaticBody3D).collision_layer
	TestLib.check(hull == Game.L_WORLD and after == 0, "a burnt-out car steps aside for a convoy (layer %d, then %d)" % [hull, after])
	truck.scripted = false
	# --- 7. ULTRA has its own fire and damage
	var tier := Game.tier_index()
	Game.set_tier_index(4)
	TestLib.check(FireFx.SOURCES.size() == 4 and DamageKeeper.MARKS.size() == 4 and int((FireFx as Script).call(&"tier_now")) == 3, "ULTRA burns and breaks with its own numbers")
	Game.set_tier_index(tier)
	DamageLedger.forget()
	L.fast(false)


static func _has(s: Variant, fn: StringName) -> bool:
	return (s as Script).get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == fn)
