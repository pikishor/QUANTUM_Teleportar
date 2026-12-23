extends RefCounted
## The body of tests/test_popin_forest_w134.gd (LOW) and tests/test_popin_forest_w134_b.gd (MED).
## w134-world (OWNER ROUND 9 item 1: "Same appearing of cars happened with trees and shrubs in forest"). The real main scene at 844x390, Game.force_touch, reward cards on
## (CrateReveal._quiet = 0); the hero goes through the forests of the west by REAL fingers only (InputEventScreenTouch / InputEventScreenDrag through Input.parse_input_event,
## tests/w116_fingers.gd):
##   1. on foot: the stick forward through the pines by the road north of the west woods
##   2. driving: ENTER by finger, GAS held, the stick steers along the west road through the forest
##   3. flying low: JUMP, FLY, the stick forward, JUMP held to keep about 18 m over the tree tops
## tests/veg_pop_lib.gd follows every plant of the vegetation (trees and their LOD meshes and impostors, bushes, ferns, grass, flowers, reeds, rocks, logs) and counts every plant whose
## drawn share jumps by half or more between two looks while it is on screen. Zero pops allowed. This file is LOW; test_popin_forest_w134_b.gd is MED.
## W134V_OLD=1 gives the old refill-time dissolve (it fails: hundreds of plants pop in view each minute).
##   tools/test.sh tests/test_popin_forest_w134.gd

const V := preload("res://tests/veg_pop_lib.gd")
const F := preload("res://tests/w116_fingers.gd")
const SECS := 12.0
const MAX_POPS := 0

var host: Node
var tree: SceneTree
var fg
var vlib
var p: Player


var tier_level := 0


func tier() -> int:
	return tier_level


func _f(n: int) -> void:
	for i in n:
		await tree.physics_frame


func run(h: Node) -> void:
	host = h
	tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(10)
	var old_size := tree.root.size
	tree.root.size = Vector2i(844, 390)
	Game.set_quality(tier())
	Game.state = &"play"
	CrateReveal._quiet = 0                                  # as on a phone: reward cards are allowed
	p = Game.player as Player
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	if RoadTraffic.instance != null:                         # w134-ci: no road traffic: the test car drives the middle of road 10 and rammed an oncoming pickup (CI 46598818385: the
		RoadTraffic.instance.enabled = false                 # crash threw the eye 3 m in three frames and stopped the car; the grass 11-15 m away changed its share by 0.6: 6 / 17 "pops")
		RoadTraffic.instance.reset()
	TestMode.god = true
	TestMode.set_weather("CLEAR")
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(12.0)
	fg = F.new(host)
	if fg.tc != null:
		fg.tc.controls_on = true
	vlib = V.new(tree.root)
	var tag := "LOW" if tier() == 0 else "MED"
	var walk: int = await _walk()
	var drive: int = await _drive()
	var fly: int = await _fly()
	TestLib.check(walk <= MAX_POPS, "[old fails] %s on foot through the forest: no tree, shrub, grass or rock pops in view (%d)" % [tag, walk])
	TestLib.check(drive <= MAX_POPS, "[old fails] %s driving through the forest: no tree, shrub, grass or rock pops in view (%d)" % [tag, drive])
	TestLib.check(fly <= MAX_POPS, "[old fails] %s flying low over the forest: no tree, shrub, grass or rock pops in view (%d)" % [tag, fly])
	fg.up_all()
	WeaponDefs.hero_mode = false
	CrateReveal._quiet = -1
	tree.root.size = old_size
	Game.state = &"menu"
	main.queue_free()
	await _f(3)


func _place(at: Vector3, yaw: float) -> void:
	at.y = TerrainHeight.height_at(at.x, at.z) + 1.0
	for i in 4:
		p.teleport_to(at)
		p.velocity = Vector3.ZERO
		await _f(8)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.1)
	var vw := VegetationWorld.instance
	if vw != null:
		vw.settle(at)
	await _f(60)


static func yaw_of(dir: Vector2) -> float:
	return atan2(-dir.x, -dir.y)


## Roam for SECS with `step` called every physics frame; returns the plant pops in view.
func _roam(tag: String, step: Callable, mover: Node3D) -> int:
	vlib.reset()
	var t := 0.0
	var k := 0
	var start := mover.global_position
	var looked := 0
	var wall0 := Time.get_ticks_msec()                                          # w147: how the run was paced (a failure on a loaded machine names its own cause)
	var pf0 := Engine.get_process_frames()
	while t < SECS:
		step.call()
		await _f(1)
		t += 1.0 / float(Engine.physics_ticks_per_second)
		k += 1
		if k % 120 == 0 and OS.get_environment("W134_DEBUG") == "1":
			print("   %s t=%.1f stick_id %d fwd_in %.2f state %s floor %s at %s v=%s fwd %s" % [tag, t, fg.tc._stick_id, Input.get_action_strength(&"move_forward"), Game.state, p.is_on_floor(), mover.global_position, (mover as Node3D).get(&"velocity") if mover == p else (mover as RigidBody3D).linear_velocity if mover is RigidBody3D else "?", -mover.global_transform.basis.z])
		if k % 3 == 0:
			var ne: int = vlib.events.size()
			vlib.scan(t)
			if vlib.events.size() > ne and OS.get_environment("W134_DEBUG") == "1":
				var vw0 := VegetationWorld.instance
				print("    + %d pops at t %.2f: refills %d centre %s eye %s vel %s ahead %s lag %.2f imp n %d" % [vlib.events.size() - ne, t, vw0.jobs_done, vw0._center, vw0.eye, vw0._vel, vw0._ahead(), vw0.lag_s, int((vw0._slots.get("imp", {"n": 0}) as Dictionary)["n"])])
			looked = maxi(looked, vlib.plants)
	var dist := Vector2(start.x, start.z).distance_to(Vector2(mover.global_position.x, mover.global_position.z))
	var vw := VegetationWorld.instance
	if vw != null:
		print("%s: refills %d, lag %.2f s (worst %.2f s), last refill's own work %.0f ms" % [tag, vw.jobs_done, vw.lag_s, vw.lag_max, vw.job_ms])
		print("%s: pace: %.0f game s took %.1f wall s in %d drawn frames (%.1f physics ticks a frame)" % [tag, SECS, float(Time.get_ticks_msec() - wall0) * 0.001, Engine.get_process_frames() - pf0,
			float(k) / maxf(1.0, float(Engine.get_process_frames() - pf0))])
		print("%s: the slowest refill: %s" % [tag, str(vw.lag_max_parts)])
		vw.lag_max = 0.0
		vw.lag_max_parts = {}
	for e in vlib.events.slice(0, 12):
		print("  VEG POP ", V.fmt(e))
	print("%s: %d plant pops in view in %.0f s over %.0f m (up to %d plant pieces followed) %s" % [tag, vlib.events.size(), SECS, dist, looked, str(vlib.by_slot())])
	TestLib.check(looked > 500, "%s: the forest is drawn round the hero (%d plant pieces)" % [tag, looked])
	return vlib.events.size() if dist > SECS * 2.5 else 999


## 1. On foot along the road through the pines south of the west woods (road 13).
func _walk() -> int:
	var on_road := _road_ahead(Vector3(-2460.0, 0.0, -1030.0), 0.0)
	var dir3 := _road_ahead(on_road, 20.0) - on_road
	await _place(on_road, yaw_of(Vector2(dir3.x, dir3.z)))
	var n: int = await _roam("on foot", func() -> void:            # the thumb leans the stick towards the road 12 m ahead
		var want := _road_ahead(p.global_position, 12.0) - p.global_position
		var yw: float = p.camera_rig.yaw
		var fwd := Vector2(-sin(yw), -cos(yw))
		var rgt := Vector2(cos(yw), -sin(yw))
		var w2 := Vector2(want.x, want.z).normalized()
		fg.stick(Vector2(w2.dot(rgt), -w2.dot(fwd)).normalized()), p)
	fg.stick(Vector2.ZERO)
	await _f(10)
	return n


## 2. Driving west on the forest road (road 10) by finger: ENTER, GAS, the stick steers to the road ahead.
func _drive() -> int:
	var vm := Game.vehicles as VehicleManager
	var at := Vector2(-1536.667, -199.63)
	var dir := Vector2(-0.7546, -0.6562)
	await _place(Vector3(at.x - dir.y * 6.0, 0.0, at.y + dir.x * 6.0), yaw_of(dir))
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"sport", Vector3(at.x, TerrainHeight.height_at(at.x, at.y) + 0.6, at.y), yaw_of(dir))
	vm._count_fixed()
	await _f(10)
	TestLib.check(car != null, "a car to drive")
	if car == null:
		return 999
	p.teleport_to(car.global_position + Vector3(-dir.y, 0.0, dir.x) * 3.0 + Vector3(0.0, 0.3, 0.0))
	await _f(20)
	for i in 180:
		if fg.button_label(&"interact") == "ENTER":
			break
		await _f(1)
	fg.press(6, &"interact")
	await _f(4)
	fg.up(6)
	await _f(20)
	TestLib.check(p.vehicle == car, "a finger on ENTER seats the hero (%s)" % fg.button_label(&"interact"))
	if p.vehicle != car:
		return 999
	fg.press(5, &"move_forward")
	var n: int = await _roam("driving", func() -> void:
		var cp := car.global_position
		var spd := (car as CharacterBody3D).velocity.length() if car is CharacterBody3D else 0.0
		if spd > 17.0 and fg.held.has(5):                                    # the thumb eases off GAS above about 60 km/h (the bends of the forest road)
			fg.up(5)
		elif spd < 14.0 and not fg.held.has(5):
			fg.press(5, &"move_forward")
		var want := _road_ahead(cp, 22.0) - cp
		want.y = 0.0
		var fwd := -car.global_transform.basis.z
		fwd.y = 0.0
		var err := fwd.signed_angle_to(want.normalized(), Vector3.UP) if want.length() > 1.0 else 0.0
		var steer := clampf(-err * 2.2, -1.0, 1.0)
		if OS.get_environment("W134_DEBUG") == "1" and Engine.get_physics_frames() % 30 == 0:
			print("    steer err %.2f steer %.2f car %s want %s" % [err, steer, cp, want])
		fg.stick(Vector2(steer, 0.0) if absf(steer) > 0.05 else Vector2(0.01, 0.0)), car)
	fg.up(5)
	fg.stick(Vector2.ZERO)
	fg.press(5, &"move_back")
	await _f(90)
	fg.up(5)
	for i in 3:
		if p.vehicle == null:
			break
		fg.press(6, &"interact")
		await _f(4)
		fg.up(6)
		await _f(30)
	return n


## The point `ahead` m further along the nearest road (the samples' own order: west on road 10 here).
func _road_ahead(pos: Vector3, ahead: float) -> Vector3:
	var sp: PackedVector2Array = TerrainRoads._sp
	var best := -1
	var bd := 1.0e9
	var q := Vector2(pos.x, pos.z)
	for i in sp.size():
		var dd := sp[i].distance_squared_to(q)
		if dd < bd:
			bd = dd
			best = i
	var i2 := best
	var run := 0.0
	while run < ahead:
		var nx: int = TerrainRoads._sn[i2]
		if nx < 0:
			break
		run += sp[i2].distance_to(sp[nx])
		i2 = nx
	return Vector3(sp[i2].x, pos.y, sp[i2].y)


## 3. Low flight west over the forest (snake FLY), about 18 m over the ground.
func _fly() -> int:
	var dir := Vector2(-0.946, 0.324)
	await _place(Vector3(-2400.0, 0.0, -490.0), yaw_of(dir))
	WeaponDefs.hero_mode = true                             # set-up: the snake flight is open (HERO MODE)
	var fly_ok := false
	for k in 3:
		fg.press(1, &"jump")
		for i in 40:
			await _f(1)
			if fg.button(&"fly") != Vector2.INF:
				break
		fg.up(1)
		fly_ok = fg.press(2, &"fly")
		if fly_ok:
			break
		await _f(40)
	await _f(6)
	fg.up(2)
	TestLib.check(fly_ok, "a finger on FLY takes off")
	fg.press(1, &"jump")
	for i in 300:
		await _f(1)
		p.snake.energy = SnakePower.max_energy()
		if p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z) >= 18.0:
			break
	var n: int = await _roam("flying low", func() -> void:
		p.snake.energy = SnakePower.max_energy()
		var hh := p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z)
		if hh < 18.0 and not fg.held.has(1):
			fg.press(1, &"jump")
		elif hh >= 18.0 and fg.held.has(1):
			fg.up(1)
		fg.stick(Vector2(0.0, -1.0)), p)
	fg.up(1)
	fg.stick(Vector2.ZERO)
	return n
