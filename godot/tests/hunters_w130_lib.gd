extends RefCounted
## w130-hunters: the shared driver of tests/test_hunters_w130.gd, _b and _c. Real scene (main.tscn), Game.force_touch, the phone-only layers on (CrateReveal._quiet = 0), a 1200 x 540 window,
## REAL finger events only for everything the hero does (tests/w116_fingers.gd: the left thumb walks him away to hide). The set-up that is not a finger: the hero is put at the test spot, made
## hard to kill (the test measures the hunt, not the fight), and the heat is set to the wanted level under test (the crime itself is not the subject); the street's own patrols and the
## encounter director are switched off so only the WANTED hunters are counted.
## It watches, every physics tick: every enemy or hunting vehicle that appears (in view = inside the camera frustum, within 160 m, with a clear line from the camera: its own check, it does
## not ask the game), the enemies that have the hero in sight (`los` within 90 m), and enemies that stand stuck (aware, out of sight of him, out of cover, moved < 0.3 m in STUCK_S s).
const Fingers := preload("res://tests/w116_fingers.gd")
const VIEW_R := 160.0
const STUCK_S := 9.0

var host: Node
var main: Node
var fg: Fingers
var p: Player
var em: EnemyManager
var vm: VehicleManager
var t := 0.0
var spawns := 0
var in_view := []                        ## descriptions of spawns the camera saw
var stuck := []                          ## descriptions of enemies that stood stuck
var _known := {}                         ## instance id -> was active last tick
var _veh := {}
var _still := {}                         ## enemy -> [anchor xz, seconds]
var old := OS.get_environment("W130H_OLD") == "1"


func setup(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	seed(130)
	host.get_tree().root.size = Vector2i(1200, 540)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await f(20)
	Game.state = &"play"
	CrateReveal._quiet = 0
	MissionGuide.auto_recover = false
	p = Game.player as Player
	em = Game.enemies as EnemyManager
	vm = Game.vehicles as VehicleManager
	fg = Fingers.new(host)
	if Encounters.current != null:
		Encounters.current.enabled = false
	em.patrol_groups().clear()
	em.clear()
	Engine.physics_ticks_per_second = 120
	Engine.time_scale = 3.0
	Engine.max_physics_steps_per_frame = 8


## w147: "the heat is gone" as a SET-UP that holds. The tests set Game.heat = 0 in the middle of a fight to watch the hunters calm down; the street is still running
## from that fight, and a citizen within NpcLife.CALL_RADIUS of the hero calls the patrol (the game's own NpcLife._try_call: 30 % a scan, heat + 0.08). With the heat
## above 0 again the hunters do not calm: "8 hunting before, 8 after", "hp lost 1346" (test_hunters_w130_c on CI, never on a quiet machine: which scan rolls the call
## depends on the frames). A calm that a new crime ends is the game working; the test's subject is the calm itself, so its set-up keeps the heat at 0 (TestMode.no_heat,
## the test menu's own switch) until heat_on(). tests/test_w147_hunters_call.gd has the fail-first run. W147H_OLD=1: the bare Game.heat = 0 of before.
func heat_gone() -> void:
	if OS.get_environment("W147H_OLD") != "1":
		TestMode.no_heat = true
	Game.heat = 0.0


## The wanted level under test is set (and the hold of heat_gone() ends).
func heat_on(level: float) -> void:
	TestMode.no_heat = false
	Game.heat = level


func teardown() -> void:
	fg.up_all()
	TestMode.no_heat = false
	Game.heat = 0.0
	MissionGuide.auto_recover = true
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	CrateReveal._quiet = -1
	Game.state = &"menu"
	Game.force_touch = false
	main.queue_free()
	await f(2)


func f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


func step() -> void:
	await host.get_tree().physics_frame
	t += 1.0 / float(Engine.physics_ticks_per_second)
	_watch()


func until(cond: Callable, secs: float) -> bool:
	var t0 := t
	while t - t0 < secs:
		if cond.call():
			return true
		await step()
	return cond.call()


func wait(secs: float) -> void:
	await until(func() -> bool: return false, secs)


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A fresh start at `at` (ground point) facing `yaw`, nobody around, heat 0. The hero is hard to kill.
func place(at: Vector3, yaw: float) -> void:
	fg.up_all()
	Game.heat = 0.0
	await f(4)
	em.clear()
	em.patrol_groups().clear()
	p.snake.cancel()
	p.snake.reset()
	p.teleport_to(at + Vector3(0.0, 0.6, 0.0))
	p.camera_rig.reset_view(yaw, -0.12)
	p.yaw = yaw
	p.velocity = Vector3.ZERO
	p.max_hp = 1.0e7
	p.hp = p.max_hp
	await f(30)
	_known.clear()
	_still.clear()
	for e in em.list:
		_known[e.get_instance_id()] = e.active


## Spawns made by the test itself (set-up) are not counted as hunters that appeared.
func forget_spawns() -> void:
	for e in em.list:
		_known[e.get_instance_id()] = e.active and not e.dead


## The left thumb pushes forward for `secs` game seconds (the hero runs away to hide), then lifts.
func walk(secs: float, dir := Vector2(0.0, -1.0)) -> void:
	fg.stick(dir)
	await wait(secs)
	fg.stick(Vector2.ZERO)
	await f(2)


## Enemies that have the hero in their sight right now (aware, line of sight, within 90 m).
func seers() -> int:
	var n := 0
	var hp := p.global_position
	for e in em.list:
		if e.active and not e.dead and e.aware and e.los and flat(e.global_position, hp) < 90.0:
			n += 1
	return n


func hunters_alive() -> int:
	var n := 0
	for e in em.list:
		if e.active and not e.dead:
			n += 1
	return n


static func camera_sees(pt: Vector3, height: float) -> bool:
	var cam := Game.camera
	if cam == null or not is_instance_valid(cam):
		return false
	var top := pt + Vector3(0.0, height, 0.0)
	if cam.global_position.distance_to(top) > VIEW_R:
		return false
	if not cam.is_position_in_frustum(top) and not cam.is_position_in_frustum(pt + Vector3(0.0, 0.2, 0.0)):
		return false
	var space := cam.get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, top, Game.L_WORLD)).is_empty()


func _watch() -> void:
	var hp := p.global_position
	for e in em.list:
		var id := e.get_instance_id()
		var was: bool = _known.get(id, false)
		if e.active and not was and not e.dead:
			spawns += 1
			if camera_sees(e.global_position, 1.3):
				in_view.append("%s at %.0f m (t %.1f)" % [e.type, flat(e.global_position, hp), t])
		_known[id] = e.active and not e.dead
		if not e.active or e.dead:
			_still.erase(e)
			continue
		var xz := Vector2(e.global_position.x, e.global_position.z)
		var busy := e.los or not e.aware or flat(e.global_position, hp) < 6.0
		if e is Operative:
			var op := e as Operative
			busy = busy or op.cover_state() != 0 or op._aim_t > 0.0 or op._burst_left > 0 or op.is_retreating()
		if not _still.has(e) or busy or xz.distance_to(_still[e][0]) > 0.3:
			_still[e] = [xz, 0.0]
		else:
			_still[e][1] += 1.0 / float(Engine.physics_ticks_per_second)
			if float(_still[e][1]) > STUCK_S:
				stuck.append("%s at (%.0f, %.0f), %.0f m from the hero" % [e.type, xz.x, xz.y, flat(e.global_position, hp)])
				_still[e] = [xz, -1.0e9]
	for v in vm.list:
		var id := v.get_instance_id()
		var hunting := v.patrol or v.has_meta(&"enemy_tank") or v.has_meta(&"hunter_heli")
		var was: bool = _veh.get(id, false)
		if hunting and v.active and not was:
			spawns += 1
			if camera_sees(v.global_position, 1.6):
				in_view.append("vehicle %s at %.0f m (t %.1f)" % [v.kind, flat(v.global_position, hp), t])
		_veh[id] = hunting and v.active


## Open-world ground: dry, gentle, outside the city plateau and away from roads, sites and the sea, near (x, z) going round the map until one fits.
func open_spot() -> Vector3:
	for k in 48:
		var a := float(k) / 48.0 * TAU
		for r: float in [1600.0, 1900.0, 2400.0]:
			var x := cos(a) * r
			var z := sin(a) * r
			var ok := true
			for dx: float in [-60.0, 0.0, 60.0]:
				for dz: float in [-60.0, 0.0, 60.0]:
					if TerrainHeight.is_water(x + dx, z + dz) or TerrainHeight.slope_at(x + dx, z + dz) > 0.25:
						ok = false
			if ok and (Game.world as City).road_point_near(Vector3(x, 0.0, z), 0.0, 120.0) == Vector3.INF:
				return Vector3(x, TerrainHeight.height_at(x, z), z)
	return Vector3.INF
