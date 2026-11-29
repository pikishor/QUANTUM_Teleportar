extends RefCounted
## w130-life LOOK BOT: the airfield folk (gates, terminal, hangar), the army base soldiers, the sky over the apron and the country, one frame each.
##   LF_OUT=<dir> QUALITY=0 BOT_RES=1200x540 BOT_USER_ARGS="--touch" tools/bot.sh res://tests/bot_w130_life.gd /tmp/x 100000 1
var _started := false
var _done := false


func step(_t: float, _dt: float) -> bool:
	if _started:
		return _done
	var tree := Engine.get_main_loop() as SceneTree
	if tree.get_first_node_in_group(&"hud") == null or not is_instance_valid(Game.player):
		return false
	_started = true
	_run(tree)
	return false


func _pf(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.physics_frame


func _at(lx: float, lz: float) -> Vector3:
	var w := Airport.to_world(Vector3(lx, 0.0, lz))
	w.y = Vehicle._terrain_y(w.x, w.z) + 0.5
	return w


func _run(tree: SceneTree) -> void:
	var out := OS.get_environment("LF_OUT") if OS.get_environment("LF_OUT") != "" else "/tmp/lf"
	DirAccess.make_dir_recursive_absolute(out)
	Game.state = &"play"
	await _pf(tree, 30)
	var p := Game.player as Player
	for i in 600:
		if TerrainRoads.built:
			break
		await _pf(tree, 2)
	var mgr := Game.enemies as EnemyManager
	if Encounters.current != null:
		Encounters.current.enabled = false
	var b := TankRoster.BASE_LOCAL
	var shots := [
		["gates", _at(1150.0, -730.0), _at(1139.0, -690.0), -0.12],
		["gates_aft", _at(1192.0, -675.0), _at(1176.0, -650.0), -0.12],
		["terminal", _at(1088.0, -720.0), _at(1099.0, -680.0), -0.1],
		["hangar", _at(1185.0, -960.0), _at(1166.0, -935.0), -0.1],
		["base", _at(b.x - 24.0, b.z + 2.0), _at(b.x - 7.0, b.z + 22.0), -0.1],
		["apron_sky", _at(1170.0, -560.0), _at(1170.0, -700.0), 0.25],
		["country_sky", Vector3(-1250.0, 0.0, 250.0), Vector3(-1250.0, 0.0, 150.0), 0.25],
	]
	var far := {}
	for e: Dictionary in SettlementFolk.entries():
		var q: Vector3 = e["pos"]
		if far.is_empty() or Vector2(q.x + 1470.0, q.z + 510.0).length() < Vector2((far["pos"] as Vector3).x + 1470.0, (far["pos"] as Vector3).z + 510.0).length():     # PINE HOLLOW
			far = e
	var fc: Vector2 = far["face"]
	shots.append(["town", (far["pos"] as Vector3) + Vector3(fc.x, 0.0, fc.y) * 9.0 + Vector3(fc.y, 0.0, -fc.x) * 3.0, far["pos"], -0.05])
	var only := OS.get_environment("LF_ONLY")
	for s in shots:
		if only != "" and not only.split(",").has(s[0]):
			continue
		var stand: Vector3 = s[1]
		var look: Vector3 = s[2]
		if s[0] == "country_sky" or s[0] == "town":
			stand.y = Vehicle._terrain_y(stand.x, stand.z) + 0.5
		if mgr != null:
			mgr.clear()
		for k in 8:                                             # far out the ground collider streams in after the jump: put him back until it holds him
			p.teleport_to(stand)
			p.velocity = Vector3.ZERO
			await _pf(tree, 15)
		var to := look - stand
		p.yaw = atan2(-to.x, -to.z)
		p.camera_rig.reset_view(p.yaw, float(s[3]))
		await _pf(tree, 300)
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		var amb = (Game.world as City).ambient
		print("LIFE SHOT %s at %s folk %d crowd near %d fauna on %d" % [s[0], p.global_position.snapped(Vector3.ONE), amb.field_folk.active_count(), amb.crowd.count_near(p.global_position, 40.0), amb.fauna.alive_count()])
	_done = true
