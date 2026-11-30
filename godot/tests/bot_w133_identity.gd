extends RefCounted
## w133-identity LOOK BOT: four street cars (red van, white delivery van, patrol car, pickup) drawn by the near-car MultiMesh, frame A; the same four handed over to real cars
## (promote, as when the hero drives up to them), frame B. With the fix A and B show the same colours; W133_OLD=1 shows the old hand-over (the van turns white, the patrol car pale).
##   ID_OUT=<dir> QUALITY=1 BOT_RES=1200x540 BOT_USER_ARGS="--touch" tools/bot.sh res://tests/bot_w133_identity.gd /tmp/x 100000 1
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


func _run(tree: SceneTree) -> void:
	var out := OS.get_environment("ID_OUT") if OS.get_environment("ID_OUT") != "" else "/tmp/w133id"
	DirAccess.make_dir_recursive_absolute(out)
	Game.state = &"play"
	await _pf(tree, 30)
	var p := Game.player as Player
	if Encounters.current != null:
		Encounters.current.enabled = false
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.set_hour(11.0)
	TestMode.set_weather("CLEAR")
	var nt := NearTraffic.instance
	var stand := Vector3(-212.0, 0.5, 13.0)
	for k in 6:
		p.teleport_to(stand)
		p.velocity = Vector3.ZERO
		await _pf(tree, 10)
	p.yaw = atan2(-1.0, 0.6)
	p.camera_rig.reset_view(p.yaw, -0.12)
	await _pf(tree, 30)
	var combos := [[3, 0], [11, 1], [9, 0], [6, 0]]
	var slots: Array[int] = []
	for k in combos.size():
		var i := k
		nt.place(i, 0, 1, VehicleSpecs.lane_offset(0, 1, CityLayout.LANE), -200.0 + float(k) * 7.5, combos[k][0], 0.01, combos[k][1], 0.0)
		slots.append(i)
	var cam := p.camera_rig.camera
	p.camera_rig.process_mode = Node.PROCESS_MODE_DISABLED
	for f in 90:
		cam.global_position = Vector3(-214.0, 3.2, 16.5)
		cam.look_at(Vector3(-188.0, 0.6, 5.0))
		for i in slots:
			nt._age[i] = 5.0
			nt._spd[i] = 0.0
			nt._cruise[i] = 0.01
		await tree.physics_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png("%s/a_near.png" % out)
	for i in slots:
		var v := nt.promote(i)
		if v != null:
			v.ai_speed = 0.0
			v.set(&"ai_cruise", 0.0)
	for f in 20:
		cam.global_position = Vector3(-214.0, 3.2, 16.5)
		cam.look_at(Vector3(-188.0, 0.6, 5.0))
		for v in (Game.vehicles as VehicleManager).list:
			if v.ai:
				v.speed = 0.0
				v.ai_speed = 0.0
		await tree.physics_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png("%s/b_real.png" % out)
	print("BOT DONE")
	_done = true
	tree.quit()
