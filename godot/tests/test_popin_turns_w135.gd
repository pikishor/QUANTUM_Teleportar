extends RefCounted
## WAVE 135 (w135-polish; critic w134: "LOW driving: 11 grass pops over 954 m, in bursts at a start from rest while the refill lags and on sharp turns: the refill covers a capsule
## along the OLD heading"). LOW tier, the real main scene at 844x390, Game.force_touch, reward cards on; REAL fingers only (ENTER, GAS, the stick: tests/w116_fingers.gd).
## The refill lag of a loaded phone is emulated the same on any machine: every vegetation refill runs at once and its buffers are held back VegetationWorld.test_hold game seconds
## from its start (1.0 s for the start, 0.8 s for the turns; the critic saw 0.2-0.45 s while driving, 1.2-1.5 s at worst), one physics tick per frame.
##   start    the car stands still in the forest by road 10 long enough for the refills to settle, then GAS is held from rest (full throttle) for 4 s
##   slalom   at speed the stick swings 0.8 left and 0.8 right every 1.3 s (sharp turns; the road pull keeps the car near the road), 9 s
## tests/veg_pop_lib.gd counts every plant piece whose drawn share jumps by half or more between two looks while it is on screen: zero allowed in each part.
## W135G_OLD=1 = the wave 134 refill (no rest prefetch, no turn margin): it fails. Run: tools/test.sh tests/test_popin_turns_w135.gd
const TIMEOUT_SECONDS := 140
const R := preload("res://tests/forest_roam_w134.gd")
var HOLD := float(OS.get_environment("T_HOLD")) if OS.get_environment("T_HOLD") != "" else 1.0           ## the start from rest (the critic: 1.5 s at worst)
var HOLD_TURN := float(OS.get_environment("T_HOLD_TURN")) if OS.get_environment("T_HOLD_TURN") != "" else 0.8     ## the sharp turns (the critic: 0.2-0.45 s while driving, 1.2 s at worst)

var r
var last_applied: Array = []


func run(h: Node) -> void:
	r = R.new()
	r.tier_level = 0
	r.host = h
	r.tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await r._f(10)
	var old_size: Vector2i = r.tree.root.size
	r.tree.root.size = Vector2i(844, 390)
	Game.set_quality(0)
	Game.state = &"play"
	CrateReveal._quiet = 0
	r.p = Game.player as Player
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
		RoadTraffic.instance.reset()
	TestMode.god = true
	TestMode.set_weather("CLEAR")
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(12.0)
	r.fg = R.F.new(h)
	if r.fg.tc != null:
		r.fg.tc.controls_on = true
	r.vlib = R.V.new(r.tree.root)
	var steps0 := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1                     # a held refill runs on the main thread (test_hold): one physics tick per frame, so its frame never makes the car jump several ticks at once
	var res := await _drive()
	Engine.max_physics_steps_per_frame = steps0
	TestLib.check(int(res.x) == 0, "[old fails] LOW, refills %.1f s late: GAS from rest in the forest: no grass, shrub, tree or rock pops in view (%d)" % [HOLD, int(res.x)])
	TestLib.check(int(res.y) == 0, "[old fails] LOW, refills %.1f s late: sharp turns at speed: no grass, shrub, tree or rock pops in view (%d)" % [HOLD_TURN, int(res.y)])
	VegetationWorld.test_hold = 0.0
	r.fg.up_all()
	CrateReveal._quiet = -1
	r.tree.root.size = old_size
	Game.state = &"menu"
	main.queue_free()
	await r._f(3)


func _drive() -> Vector2i:
	var p: Player = r.p
	var fg = r.fg
	var vm := Game.vehicles as VehicleManager
	var at := Vector2(-1536.667, -199.63)
	var dir := Vector2(-0.7546, -0.6562)
	await r._place(Vector3(at.x - dir.y * 6.0, 0.0, at.y + dir.x * 6.0), R.yaw_of(dir))
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"sport", Vector3(at.x, TerrainHeight.height_at(at.x, at.y) + 0.6, at.y), R.yaw_of(dir))
	vm._count_fixed()
	await r._f(10)
	TestLib.check(car != null, "a car to drive")
	if car == null:
		return Vector2i(999, 999)
	p.teleport_to(car.global_position + Vector3(-dir.y, 0.0, dir.x) * 3.0 + Vector3(0.0, 0.3, 0.0))
	await r._f(20)
	for i in 180:
		if fg.button_label(&"interact") == "ENTER":
			break
		await r._f(1)
	fg.press(6, &"interact")
	await r._f(4)
	fg.up(6)
	await r._f(20)
	TestLib.check(p.vehicle == car, "a finger on ENTER seats the hero (%s)" % fg.button_label(&"interact"))
	if p.vehicle != car:
		return Vector2i(999, 999)
	VegetationWorld.test_hold = HOLD
	await r._f(int(HOLD * 60.0 * 3.0))                       # at rest: the late refills settle round the standing car
	# START: full GAS from rest (the stick keeps the road)
	fg.press(5, &"move_forward")
	var start_pops := await _part("start from rest", 4.0, func(_t: float) -> Vector2:
		return Vector2(_steer_to_road(car), 0.0), car)
	# SLALOM: sharp turns at speed
	VegetationWorld.test_hold = HOLD_TURN
	var slalom := await _part("sharp turns", 9.0, func(t: float) -> Vector2:
		var spd := (car as CharacterBody3D).velocity.length() if car is CharacterBody3D else 0.0
		if spd > 22.0 and fg.held.has(5):
			fg.up(5)
		elif spd < 18.0 and not fg.held.has(5):
			fg.press(5, &"move_forward")
		var road := _steer_to_road(car)
		var swing := 0.8 if int(t / 1.3) % 2 == 0 else -0.8
		return Vector2(clampf(road * 0.6 + swing, -1.0, 1.0), 0.0), car)
	fg.up(5)
	fg.stick(Vector2.ZERO)
	fg.press(5, &"move_back")
	await r._f(60)
	fg.up(5)
	return Vector2i(start_pops, slalom)


func _steer_to_road(car: Node3D) -> float:
	var cp := car.global_position
	var want: Vector3 = r._road_ahead(cp, 22.0) - cp
	want.y = 0.0
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	var err := fwd.signed_angle_to(want.normalized(), Vector3.UP) if want.length() > 1.0 else 0.0
	return clampf(-err * 2.2, -1.0, 1.0)


## `secs` of driving with the stick from `stick(t)` every frame; the plant pops in view.
func _part(tag: String, secs: float, stick: Callable, mover: Node3D) -> int:
	var vlib = r.vlib
	vlib.reset()
	var t := 0.0
	var k := 0
	var start := mover.global_position
	var looked := 0
	var inst_max := 0
	var tris_max := 0
	var job_max := 0.0
	while t < secs:
		var s: Vector2 = stick.call(t)
		r.fg.stick(s if absf(s.x) > 0.05 else Vector2(0.01, 0.0))
		await r._f(1)
		t += 1.0 / float(Engine.physics_ticks_per_second)
		k += 1
		if OS.get_environment("W134_DEBUG") == "1" and VegetationWorld.instance.dbg_applied != last_applied:
			last_applied = VegetationWorld.instance.dbg_applied
			print("    applied at t %.2f eye %s: %s" % [t, VegetationWorld.instance.eye, last_applied])
		if k % 3 == 0:
			var ne: int = vlib.events.size()
			vlib.scan(t)
			if vlib.events.size() > ne and OS.get_environment("W134_DEBUG") == "1":
				var vw0 := VegetationWorld.instance
				print("    + %d pops at t %.2f: refills %d eye %s vel %s acc %s turn %.2f peak %.2f; on screen %s; running %s" % [vlib.events.size() - ne, t, vw0.jobs_done, vw0.eye, vw0._vel, vw0._acc, vw0._turn, vw0._turn_peak, vw0.dbg_applied, vw0.dbg_job])
			looked = maxi(looked, vlib.plants)
			var st := VegetationWorld.instance.stats()
			inst_max = maxi(inst_max, int(st["instances"]))
			tris_max = maxi(tris_max, int(st["tris"]))
			job_max = maxf(job_max, VegetationWorld.instance.job_ms)
	var dist := Vector2(start.x, start.z).distance_to(Vector2(mover.global_position.x, mover.global_position.z))
	for e in vlib.events.slice(0, 10):
		print("  VEG POP ", R.V.fmt(e))
	print("%s: refill cost: at most %d instances, %d triangles in the buffers, %.0f ms of refill work" % [tag, inst_max, tris_max, job_max])
	print("%s: %d plant pops in view in %.0f s over %.0f m (up to %d plant pieces followed) %s" % [tag, vlib.events.size(), secs, dist, looked, str(vlib.by_slot())])
	TestLib.check(looked > 500 and dist > secs * 4.0, "%s: the forest is drawn round the car (%d plant pieces) and the car drove (%.0f m)" % [tag, looked, dist])
	return vlib.events.size()
