extends RefCounted
## w130-critic REVIEW BOT: walks / drives the wave 130 world with REAL FINGERS (tests/w116_fingers.gd) in the real main scene, Game.force_touch, phone-only layers on, and saves frames of what the
## player sees with draws, primitives, script time and a census (people, cars, animals, enemies) around the hero.
## Set-up by code only: the hero is put at each spot, the hour is set, and in "wanted" the heat is set (the crime is not the subject).
##   C_OUT=<dir> C_MODE=walk|drive|wanted|dense C_HOUR=11 QUALITY=1 BOT_RES=1200x540 BOT_USER_ARGS="--touch" BOT_TIMEOUT=900 tools/bot.sh res://tests/bot_w130_critic.gd /tmp/x 100000 1
const Fingers := preload("res://tests/w116_fingers.gd")
var _started := false
var _done := false
var p: Player
var vm: VehicleManager
var em: EnemyManager
var fg: Fingers
var out := ""
var tree: SceneTree


func step(_t: float, _dt: float) -> bool:
	if _started:
		return _done
	tree = Engine.get_main_loop() as SceneTree
	if tree.get_first_node_in_group(&"hud") == null or not is_instance_valid(Game.player):
		return false
	_started = true
	_run()
	return false


func _f(n: int) -> void:
	for i in n:
		await tree.physics_frame
		await tree.process_frame


func _stats() -> String:
	var dr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var sc := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	return "draws=%d prims=%dk script=%.1fms" % [dr, pr / 1000, sc]


func _census() -> String:
	var amb = (Game.world as City).ambient
	var hp := p.global_position
	var en := 0
	var en_near := 0
	for e in em.list:
		if e.active and not e.dead:
			en += 1
			if e.global_position.distance_to(hp) < 60.0:
				en_near += 1
	var wl := 0
	for w in tree.root.find_children("*", "WildlifeWorld", true, false):
		if w.has_method("alive_count"):
			wl = int(w.call("alive_count"))
	var s: Dictionary = amb.stats()
	return "people40=%d crowd=%d near_cars=%d road_cars=%d parked=%d fauna=%d field=%d wild=%d enemies=%d near60=%d heat=%.2f hp=%.0f" % [
		amb.crowd.count_near(hp, 40.0), s["crowd_alive"], s["near_cars"], s["road_cars"], s["parked_cars"], s["fauna_alive"], amb.field_folk.active_count(), wl,
		en, en_near, Game.heat, p.hp]


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("SHOT %s at %s %s | %s" % [name, p.global_position.snapped(Vector3.ONE), _stats(), _census()])


func _tap(action: StringName) -> bool:
	if not fg.press(6, action):
		print("NO BUTTON ", action)
		return false
	await _f(3)
	fg.up(6)
	await _f(3)
	return true


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, Vehicle._terrain_y(x, z) + 0.6, z)


func _put(at: Vector3, yaw: float, pitch := -0.1) -> void:
	fg.up_all()
	for k in 4:
		p.teleport_to(at)
		p.velocity = Vector3.ZERO
		await _f(5)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, pitch)
	await _f(10)


func _spots() -> Array:
	var b := TankRoster.BASE_LOCAL
	var town := Vector3.INF
	for e: Dictionary in SettlementFolk.entries():
		var q: Vector3 = e["pos"]
		if town == Vector3.INF or q.length() < town.length():
			town = q
	var ap := func(lx: float, lz: float) -> Vector3:
		var w := Airport.to_world(Vector3(lx, 0.0, lz))
		return _ground(w.x, w.z)
	return [
		["city", _ground(Game.player.global_position.x, Game.player.global_position.z)],
		["city_mid", _ground(-200.0, -120.0)],
		["town", _ground(town.x + 6.0, town.z + 6.0)],
		["gates", ap.call(1139.0, -690.0)],
		["terminal", ap.call(1099.0, -680.0)],
		["base", ap.call(b.x - 7.0, b.z + 22.0)],
		["country", _ground(-1250.0, 250.0)],
		["country2", _ground(1500.0, 1300.0)],
	]


func _run() -> void:
	out = OS.get_environment("C_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	for q in tree.root.find_children("*", "AutoQuality", true, false):
		(q as AutoQuality).enabled = false
	p = Game.player as Player
	vm = Game.vehicles as VehicleManager
	em = Game.enemies as EnemyManager
	Game.force_touch = true
	Game.state = &"play"
	CrateReveal._quiet = 0
	fg = Fingers.new(tree.root)
	await _f(30)
	for i in 600:
		if TerrainRoads.built:
			break
		await _f(2)
	var dn: DayNight = (Game.world as City).day_night
	dn.frozen = true
	var hour := float(OS.get_environment("C_HOUR")) if OS.get_environment("C_HOUR") != "" else 11.0
	dn.set_hour(hour)
	for w in tree.root.find_children("*", "Weather", true, false):
		w.call("set_state", &"clear", true)
	Engine.physics_ticks_per_second = 120
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 2.0
	var mode := OS.get_environment("C_MODE")
	await call("_" + mode)
	print("BOT DONE")
	_done = true
	tree.quit()


## Walk each spot by the left thumb, three frames: arrive, after 5 s of walking, after turning round.
func _walk() -> void:
	var only := OS.get_environment("C_ONLY")
	var tag := "d" if dn_day() else "n"
	for s in _spots():
		if only != "" and not only.split(",").has(s[0]):
			continue
		await _put(s[1], randf() * TAU)
		await _f(40)
		await _shot("%s_%s_a" % [s[0], tag])
		var p0 := p.global_position
		fg.stick(Vector2(0.0, -1.0))
		await _f(60)
		fg.stick(Vector2.ZERO)
		await _f(5)
		print("WALKED %.1f m" % p0.distance_to(p.global_position))
		await _shot("%s_%s_b" % [s[0], tag])


func dn_day() -> bool:
	return DayNight.night_now < 0.5


## Board a parked car by the ENTER button and drive with the thumb out of the city along a road for a while.
func _drive() -> void:
	var at := _ground(Game.player.global_position.x, Game.player.global_position.z)
	var v := vm.spawn_parked(&"sedan", at + Vector3(4.0, 0.0, 0.0), 0.0)
	await _f(10)
	if v == null:
		print("NO CAR")
		return
	p.teleport_to(v.global_position + v.right() * 2.5 + Vector3(0.0, 0.3, 0.0))
	await _f(20)
	for i in 50:
		if fg.button_label(&"interact") == "ENTER":
			break
		fg.stick(Vector2(-1.0, 0.0))
		await _f(2)
	fg.stick(Vector2.ZERO)
	await _tap(&"interact")
	await _f(30)
	print("BOARD -> ", p.vehicle == v)
	if p.vehicle != v:
		return
	for k in 12:
		fg.stick(Vector2(0.0, -1.0))
		await _f(150)
		await _shot("drive_%02d" % k)
		print("DRIVE speed=%.1f" % v.speed)
		if v.speed < 2.0:
			fg.stick(Vector2(0.0, 1.0))
			await _f(60)
			fg.stick(Vector2(1.0, -1.0))
			await _f(60)


## Wanted to max in the city: run, hide behind a block, wait for the hunt.
func _wanted() -> void:
	TestMode.god = true
	var sp := _spots()
	var where: Vector3 = sp[0][1] if OS.get_environment("C_WHERE") != "open" else sp[6][1]
	var w := Game.world as City
	var rp: Vector3 = w.road_point_near(where, 0.0, 40.0)
	if rp.is_finite():
		where = Vector3(rp.x, 0.6, rp.z)
	await _put(where, 0.0)
	var best := 0.0
	var bl := -1.0
	for k in 8:                                                   # the yaw with the longest clear line ahead (along the street)
		var yw := float(k) * TAU / 8.0
		var fwd := Vector3(-sin(yw), 0.0, -cos(yw))
		var q := PhysicsRayQueryParameters3D.create(where + Vector3(0.0, 1.5, 0.0), where + Vector3(0.0, 1.5, 0.0) + fwd * 120.0, Game.L_WORLD)
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		var l := 120.0 if hit.is_empty() else where.distance_to(hit["position"])
		if l > bl:
			bl = l
			best = yw
	await _put(where, best)
	em.patrol_groups().clear()
	em.clear()
	Game.heat = 5.0
	for k in 10:
		fg.stick(Vector2(0.0, -1.0) if k < 4 else Vector2.ZERO)
		if k == 7:
			fg.look(400.0, 0.0, 8)
		await _f(120)
		await _shot("wanted_%02d" % k)
		var nh := 0
		for v in vm.list:
			if v.active and (v.patrol or v.has_meta(&"hunter_heli") or v.has_meta(&"enemy_tank")):
				nh += 1
		var cam := Game.camera
		var close := 1.0e9
		var ctype := ""
		for e in em.list:
			if e.active and not e.dead:
				var d := cam.global_position.distance_to(e.global_position + Vector3(0.0, 1.0, 0.0))
				if d < close:
					close = d
					ctype = String(e.type)
		print("WANTED t=%d level=%d hunter_vehicles=%d nearest_enemy_to_camera=%.1f m (%s) cam_to_hero=%.1f" % [k, Wanted.level_of(Game.heat), nh, close, ctype, cam.global_position.distance_to(p.global_position)])
	fg.stick(Vector2.ZERO)
	var hu := Hunters.current
	if hu != null and hu.heli != null and is_instance_valid(hu.heli):
		var to := hu.heli.global_position - p.global_position
		p.yaw = atan2(-to.x, -to.z)
		p.camera_rig.reset_view(p.yaw, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.2, 0.9))
		await _f(6)
		await _shot("wanted_heli")
		print("HELI at %s roof %.0f" % [hu.heli.global_position.snapped(Vector3.ONE), (Game.world as City).layout.height_at(hu.heli.global_position.x, hu.heli.global_position.z)])
	Game.heat = 0.0
	await _f(300)
	await _shot("wanted_calm")


## The densest spots, frames and draws only.
func _dense() -> void:
	for s in _spots():
		await _put(s[1], 0.0)
		await _f(200)
		for k in 4:
			p.yaw = float(k) * PI * 0.5
			p.camera_rig.reset_view(p.yaw, -0.1)
			await _f(40)
			await _shot("dense_%s_%d" % [s[0], k])
