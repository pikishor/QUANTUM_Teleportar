extends RefCounted
## w131-testarea LOOK BOT: the TEST GROUNDS from several stands (hub, range, blast pad, track, tank course, snake course, air strip, from the air), one frame each, plus a panel shot.
##   TA_OUT=<dir> TA_ONLY=hub,range QUALITY=1 BOT_RES=1200x540 BOT_USER_ARGS="--touch" tools/bot.sh res://tests/bot_w131_testarea.gd /tmp/x 100000 1
const D := preload("res://scripts/testarea/test_area_data.gd")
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
	var out := OS.get_environment("TA_OUT") if OS.get_environment("TA_OUT") != "" else "/tmp/ta"
	DirAccess.make_dir_recursive_absolute(out)
	Game.state = &"play"
	await _pf(tree, 30)
	var p := Game.player as Player
	if Encounters.current != null:
		Encounters.current.enabled = false
	var hour := float(OS.get_environment("TA_HOUR")) if OS.get_environment("TA_HOUR") != "" else 11.0
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.set_hour(hour)
	TestMode.set_weather(String(OS.get_environment("TA_WEATHER")) if OS.get_environment("TA_WEATHER") != "" else "CLEAR")
	TestArea.go_there()
	await _pf(tree, 60)
	print("BUILD MS ", TestArea.instance.build_ms)
	# stand (local), look at (local), pitch, up
	var shots := [
		["hub", Vector2(-30.0, -200.0), Vector2(10.0, -250.0), -0.08, 0.0],
		["range", Vector2(-330.0, -175.0), Vector2(-330.0, -60.0), -0.04, 0.0],
		["range_far", Vector2(-345.0, -120.0), Vector2(-330.0, -168.0), -0.12, 0.0],
		["blast", Vector2(-300.0, 130.0), Vector2(-330.0, 190.0), -0.12, 0.0],
		["track", Vector2(250.0, -112.0), Vector2(150.0, -80.0), -0.1, 0.0],
		["tank", Vector2(240.0, -50.0), Vector2(230.0, 40.0), -0.12, 0.0],
		["snake", Vector2(-240.0, 300.0), Vector2(-100.0, 290.0), 0.12, 0.0],
		["strip", Vector2(140.0, -300.0), Vector2(-200.0, -336.0), -0.06, 0.0],
		["spawn", Vector2(-92.0, -248.0), Vector2(-110.0, -186.0), -0.15, 0.0],
	]
	var only := OS.get_environment("TA_ONLY")
	for s in shots:
		if only != "" and not only.split(",").has(s[0]):
			continue
		var stand := D.world(s[1], 0.5)
		var look := D.world(s[2])
		for k in 6:
			p.teleport_to(stand)
			p.velocity = Vector3.ZERO
			await _pf(tree, 15)
		var to := look - stand
		p.yaw = atan2(-to.x, -to.z)
		p.camera_rig.reset_view(p.yaw, float(s[3]))
		await _pf(tree, 200)
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		print("SHOT ", s[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	for aer: Array in [["aerial", Vector3(0.0, 420.0, 520.0), Vector3(0.0, 0.0, 0.0)], ["aerial_track", Vector3(250.0, 120.0, 260.0), Vector3(250.0, 0.0, 30.0)], ["aerial_west", Vector3(-330.0, 110.0, 330.0), Vector3(-330.0, 0.0, 60.0)]]:
		if only != "" and not only.split(",").has(aer[0]):
			continue
		var cam := p.camera_rig.camera
		var c0: Vector3 = aer[1]
		var c1: Vector3 = aer[2]
		p.camera_rig.process_mode = Node.PROCESS_MODE_DISABLED
		cam.far = 4000.0
		for k in 40:
			cam.global_position = Vector3(D.CENTRE.x + c0.x, c0.y, D.CENTRE.y + c0.z)
			cam.look_at(Vector3(D.CENTRE.x + c1.x, c1.y, D.CENTRE.y + c1.z))
			await _pf(tree, 1)
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, aer[0]])
		p.camera_rig.process_mode = Node.PROCESS_MODE_INHERIT
		await _pf(tree, 5)
	if only == "" or only.split(",").has("panel"):
		var ta := TestArea.instance
		ta.go_station(&"blast")
		await _pf(tree, 60)
		ta.set_off(&"frag_grenade" if BlastTable.has_entry(&"frag_grenade") else ta.blast_ids()[0])
		await _pf(tree, 20)
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/panel_blast.png" % out)
		ta.go_station(&"spawn")
		await _pf(tree, 60)
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/panel_spawn.png" % out)
		ta.go_station(&"range")
		await _pf(tree, 40)
		ta._range_start()
		await _pf(tree, 60)
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/run_range.png" % out)
		ta.end_run()
	print("BOT DONE")
	_done = true
	tree.quit()
