extends RefCounted
## W148 LESS WORK PER FRAME, THE SAME ANSWERS (found with the engine's function profiler, godot -d --profiling, on tests/cpu_probe.gd). The checks count work, not milliseconds.
##  C1 the ladder in front of the hero is found among the ladders of his cell, not among all of the city; the answer is the list's own at 600 places
##  C2 the street door within reach: the same
##  C3 the building that opens: the same
##  C4 the weapon crates: the ones that can be opened or drawn are the same; the distances taken fall to a third or less
##  C5 a scenery car on a bridge far from the hero takes every third step with the time that passed: it is where it would have been
## Old behaviour: W148P_OLD=1.

const Lib := preload("res://tests/w120_reach_lib.gd")
const TIMEOUT_SECONDS := 140.0
var L: Lib


func _ladders() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tr := Traversal.new()
	var p := Game.player as Player
	var home := p.global_position
	var same := 0
	var hits := 0
	var was := Traversal.by_cell
	Traversal.looked = 0
	var asked := 0
	for k in 600:
		var z: Dictionary = Traversal.zones[rng.randi() % Traversal.zones.size()]
		var out: Vector3 = z["out"]
		p.global_position = (z["base"] as Vector3) + out * rng.randf_range(-0.6, 1.6) + out.cross(Vector3.UP) * rng.randf_range(-0.9, 0.9) + Vector3(0, rng.randf_range(0.0, 3.0), 0)
		var got: Array = []
		for m in [was, false]:
			var l0 := Traversal.looked
			Traversal.by_cell = m
			tr._zone = {}
			got.append([tr._try_ladder(p, -out), tr._zone.get("base")])
			if m != was or not was:
				Traversal.looked = l0
			if m == was and got.size() == 1 and not was:
				Traversal.looked = l0 + Traversal.zones.size()
			if got.size() == 1:
				asked += 1
		same += 1 if got[0] == got[1] else 0
		hits += 1 if got[1][0] else 0
	Traversal.by_cell = was
	p.global_position = home
	TestLib.check(same == 600 and hits > 100, "C1 the ladder found by cell is the ladder of the whole list at %d of 600 places (%d with a ladder)" % [same, hits])
	TestLib.check(Traversal.looked < asked * 12, "C1 [old fails] ladders looked at per physics tick: %.1f of %d" % [float(Traversal.looked) / asked, Traversal.zones.size()])


func _doors() -> void:
	var ig := InteriorGameplay.instance
	var all := ig.doors()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var same := 0
	var hits := 0
	var was := InteriorGameplay.by_cell
	var looked := 0
	for k in 600:
		var at: Vector3 = (all[rng.randi() % all.size()]["pos"] as Vector3) + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
		InteriorGameplay.by_cell = was
		var l0 := ig.looked
		var a := ig.nearest_door(at)
		looked += ig.looked - l0
		InteriorGameplay.by_cell = false
		var b := ig.nearest_door(at)
		same += 1 if a.get("id") == b.get("id") else 0
		hits += 1 if not b.is_empty() else 0
	InteriorGameplay.by_cell = was
	TestLib.check(same == 600 and hits > 60, "C2 the door found by cell is the door of the whole list at %d of 600 places (%d with a door)" % [same, hits])
	TestLib.check(looked < 600 * 20, "C2 [old fails] doors measured per look: %.1f of %d" % [looked / 600.0, all.size()])


func _towers() -> void:
	var tf := TowerFloors.instance
	if tf.towers.is_empty():
		tf._collect()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var same := 0
	var hits := 0
	var was := TowerFloors.by_cell
	var looked := 0
	for k in 600:
		var at := Vector3(rng.randf_range(-360, 360), 0, rng.randf_range(-360, 360))
		var got: Array = []
		for m in [was, false]:
			TowerFloors.by_cell = m
			var l0 := tf.looked
			var bd := TowerFloors.NEAR
			var best := -1
			for tw: Dictionary in tf._towers_near(at):
				var d := TowerFloors._rect_dist((tw["lot"] as CityLayout.Lot).rect, at)
				if d < bd:
					bd = d
					best = (tw["lot"] as CityLayout.Lot).index
			if got.is_empty():
				looked += tf.looked - l0
			got.append(best)
		same += 1 if got[0] == got[1] else 0
		hits += 1 if got[1] >= 0 else 0
	TowerFloors.by_cell = was
	TestLib.check(same == 600 and hits > 100, "C3 the building that opens is the same at %d of 600 places (%d beside one)" % [same, hits])
	TestLib.check(looked < 600 * 25, "C3 [old fails] footprints measured per scan: %.1f of %d" % [looked / 600.0, tf.towers.size()])


func _crates() -> void:
	var wc: WeaponCrates = null
	for n in host.find_children("*", "WeaponCrates", true, false):
		wc = n
	var p := Game.player as Player
	var home := p.global_position
	var was := WeaponCrates.by_list
	var ok := true
	var drawn := 0
	for k in 12:
		var cp := WeaponLadder.crate_pos((k * 7) % wc.count())
		if cp.y < -900.0:
			continue
		p.global_position = cp + Vector3(40.0, 0.0, 25.0)
		var got: Array = []
		for m in [was, false]:
			WeaponCrates.by_list = m
			wc._refresh()
			got.append(wc._mm_crate.visible_instance_count)
		drawn += int(got[1])
		ok = ok and got[0] == got[1]
	WeaponCrates.by_list = was
	p.global_position = home
	wc._near_t = 0.0
	TestLib.check(ok and drawn > 0, "C4 the crates drawn from the short list are the crates of the whole list (%d drawn at 12 places)" % drawn)
	wc.looked = 0
	var pf0 := Engine.get_physics_frames()
	await L.f(90)
	var rate := float(wc.looked) * 60.0 / float(Engine.get_physics_frames() - pf0)
	TestLib.check(rate < float(wc.count()) * 8.0, "C4 [old fails] crate distances per game second: %.1f (%d crates)" % [rate, wc.count()])


func _bridge() -> void:
	var bw: BridgeWorld = null
	for n in host.find_children("*", "BridgeWorld", true, false):
		bw = n
	var car: BridgeTraffic = bw.traffic[0]
	await L.tp(car.anchor + Vector3(330.0, 0.0, 0.0), 0.0)
	await L.f(70)
	var far: Array = bw.traffic.filter(func(t: BridgeTraffic) -> bool: return t.active and not t.waiting and t.global_position.distance_to(Game.player.global_position) > BridgeTraffic.FAR_STEP + 30.0)
	var m0: Array = far.map(func(t: BridgeTraffic) -> float: return t.moved)
	BridgeTraffic.steps = 0
	var f0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() - f0 < 60:
		await host.get_tree().physics_frame
	var ticks := Engine.get_physics_frames() - f0
	var on := bw.traffic.filter(func(t: BridgeTraffic) -> bool: return t.active).size()
	var worst := 0.0
	for i in far.size():
		var want: float = far[i].v * ticks / float(Engine.physics_ticks_per_second)
		worst = maxf(worst, absf(far[i].moved - float(m0[i]) - want) / maxf(want, 1.0))
	TestLib.check(far.size() > 0 and worst < 0.35, "C5 %d far cars drove on at their speed (worst difference %.0f %%)" % [far.size(), worst * 100.0])
	var all: int = bw.traffic.size()                                      # (the waiting ones step too: they look for a gap to drive in)
	var away: int = bw.traffic.filter(func(t: BridgeTraffic) -> bool: return t.global_position.distance_to(Game.player.global_position) > BridgeTraffic.FAR_STEP).size()
	var most := ((all - away) + away / 3.0) * ticks * 1.15 + 5.0
	TestLib.check(away >= 4 and BridgeTraffic.steps < most, "C5 [old fails] steps of %d scenery cars (%d driving, %d far) in %d ticks: %d, at most %.0f" % [all, on, away, ticks, BridgeTraffic.steps, most])


var host: Node

func run(h: Node) -> void:
	host = h
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(0)
	await L.f(20)
	_ladders()
	_doors()
	_towers()
	await _crates()
	await _bridge()
