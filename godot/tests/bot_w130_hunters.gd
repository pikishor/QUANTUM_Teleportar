extends RefCounted
## w130-hunters LOOK BOT: frames from the GAME camera while the wanted hunters come for the hero (city at level 3 with the helicopter, the open world at level 2, a night hunt), real fingers
## for the hero (tests/w116_fingers.gd), Game.force_touch, phone-only layers on. Set-up by code: the hero's place and the heat level.
##   H_OUT=<dir> QUALITY=1 BOT_RES=1200x540 BOT_USER_ARGS="--touch" BOT_TIMEOUT=600 tools/bot.sh res://tests/bot_w130_hunters.gd /tmp/x 100000 1
const Fingers := preload("res://tests/w116_fingers.gd")
var _started := false
var _done := false
var p: Player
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


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	var em := Game.enemies as EnemyManager
	var near := []
	for e in em.list:
		if e.active and not e.dead:
			near.append("%s %.0fm%s" % [e.type, e.global_position.distance_to(p.global_position), " LOS" if e.los else ""])
	print("SHOT %s draws=%d heat=%.1f hunters=%s" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Game.heat, near])


func _place(at: Vector3, yaw: float) -> void:
	fg.up_all()
	Game.heat = 0.0
	(Game.enemies as EnemyManager).clear()
	p.snake.cancel()
	p.snake.reset()
	p.teleport_to(at + Vector3(0.0, 0.6, 0.0))
	p.camera_rig.reset_view(yaw, -0.12)
	p.yaw = yaw
	p.max_hp = 1.0e7
	p.hp = p.max_hp
	await _f(20)


func _run() -> void:
	out = OS.get_environment("H_OUT")
	if out == "":
		out = "/tmp/w130_hunters"
	DirAccess.make_dir_recursive_absolute(out)
	p = Game.player as Player
	fg = Fingers.new(tree.root.get_child(0))
	Game.state = &"play"
	CrateReveal._quiet = 0
	if Encounters.current != null:
		Encounters.current.enabled = false
	var em := Game.enemies as EnemyManager
	em.patrol_groups().clear()
	var city := Game.world as City
	var dn := tree.root.find_children("*", "DayNight", true, false)
	var day: DayNight = dn[0] as DayNight if not dn.is_empty() else null
	if day != null:
		day.hour = 11.0
		day.frozen = true
	var part := OS.get_environment("H_PART")                 # "" all, "open" the open world only
	var at: Vector3
	if part == "":
		# city, level 3
		at = city.road_point_near(Vector3(60.0, 0.0, 60.0), 0.0, 30.0)
		await _place(Vector3(at.x, 0.0, at.z), 0.7)
		Game.heat = 3.4
		fg.stick(Vector2(0.0, -1.0))
		await _f(90)
		fg.stick(Vector2.ZERO)
		for i in 4:
			await _f(150)
			await _shot("city_l3_%d" % i)
			fg.look(160.0, 0.0)
	# open world, level 2
	var spot := Vector3(1500.0, 0.0, 0.0)
	spot.y = TerrainHeight.height_at(spot.x, spot.z)
	await _place(spot, 1.0)
	Game.heat = 1.9
	fg.stick(Vector2(0.0, -1.0))
	await _f(90)
	fg.stick(Vector2.ZERO)
	for i in 3:
		await _f(180)
		await _shot("open_l2_%d" % i)
		fg.look(200.0, 0.0)
	if part == "open":
		_done = true
		return
	# night, level 2 in the city
	if day != null:
		day.hour = 23.5
		day.frozen = false
		await _f(3)
		day.frozen = true
	at = city.road_point_near(Vector3(-200.0, 0.0, -60.0), 0.0, 30.0)
	await _place(Vector3(at.x, 0.0, at.z), 2.0)
	Game.heat = 2.4
	for i in 3:
		await _f(200)
		await _shot("night_l2_%d" % i)
		fg.look(200.0, 0.0)
	Game.heat = 0.0
	await _f(240)
	await _shot("calm")
	_done = true
