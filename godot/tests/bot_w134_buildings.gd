extends RefCounted
## WAVE 134 BUILDINGS look bot: the real game at phone aspect, the phone HUD. One PNG per view in W134_OUT: the setback building of tests/test_buildings_w134.gd from the street,
## its shop floor, every floor, the roof terrace with the ladder, the upper roof; a tower's glowing door, a warehouse hall. Placement by teleport (pictures only; the walk is the test).
##   W134_OUT=<dir> BOT_RES=1200x540 BOT_USER_ARGS=--touch ENGINE_ARGS="--fixed-fps 30" QUALITY=0 BOT_TIMEOUT=600 tools/bot.sh res://tests/bot_w134_buildings.gd /tmp/x 100000 1
var _started := false
var _done := false
var tree: SceneTree
var p: Player
var out := ""


func step(_t: float, _dt: float) -> bool:
	if _started:
		return _done
	tree = Engine.get_main_loop() as SceneTree
	if tree.get_first_node_in_group(&"hud") == null or not is_instance_valid(Game.player):
		return false
	_started = true
	_run()
	return false


func frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	var tm = TowerFloors.instance.get_node_or_null("TowerMesh")
	print("W134 open ", TowerFloors.open_lot, " foes ", TowerFloors.instance.people()["foes"].size(), " actors ", TowerFloors.instance.people()["actors"].size())
	print("W134 shot ", name, " pos ", p.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " open ", TowerFloors.open_lot, " floor ", TowerFloors.current().get("floor", -1))


func place(pos: Vector3, look_at: Vector3, pitch := -0.08) -> void:
	var yaw := atan2(-(look_at.x - pos.x), -(look_at.z - pos.z))
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.camera_rig.reset_view(yaw, pitch)
	p.yaw = yaw
	await frames(45)


func _run() -> void:
	out = OS.get_environment("W134_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	Game.state = &"play"
	CrateReveal._quiet = 0
	p = Game.player as Player
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	var tf := TowerFloors.instance
	tf.nearest(Game.SPAWN)
	var tw := {}
	for t in tf.towers:
		var lv0 := TowerFloors.levels_of(t["lot"], TowerFloors.top_of(t))
		var ff := TowerFloors.foe_floor_of(t)
		if t.has("h") and lv0.size() <= 6 and ff >= 1 and ff < lv0.size() - 2 and (tw.is_empty() or (t["lot"] as CityLayout.Lot).index < (tw["lot"] as CityLayout.Lot).index):
			tw = t
	var lot: CityLayout.Lot = tw["lot"]
	var H := TowerFloors.top_of(tw)
	var lv := TowerFloors.levels_of(lot, H)
	var iu := TowerFloors.inner_u(tw)
	var iv := TowerFloors.inner_v(tw)
	if OS.get_environment("W134_ONLY") == "front":
		tf.nearest(Game.SPAWN)
		var best := {}
		for d: Dictionary in Game.world.doors:
			if d.get("tower", false) and (best.is_empty() or (d["pos0"] as Vector3).distance_to(Game.SPAWN) < (best["pos0"] as Vector3).distance_to(Game.SPAWN)):
				best = d
		for d: Dictionary in [best]:
			if true:
				var n0: Vector3 = d["n0"]
				await place(d["pos0"] + n0 * 7.0, (d["pos0"] as Vector3) - n0 * 2.0 + Vector3.UP * 2.0)
				await shot("15_old_use_spot_%d" % int(d["id"]))
				await place(d["pos"] + (d["normal"] as Vector3) * 7.0, (d["pos"] as Vector3) - (d["normal"] as Vector3) * 2.0 + Vector3.UP * 2.0)
				await shot("16_walkin_door_%d" % int(d["id"]))
				break
		_done = true
		return
	if OS.get_environment("W134_ONLY") == "roof":
		await place(TowerFloors.at(tw, 1.0, 5.6, H + 0.05), TowerFloors.at(tw, 6.0, 0.0, H + 1.5), -0.05)
		await shot("09_terrace")
		var z0 := {}
		for zz: Dictionary in tf._zones:
			if z0.is_empty() or float(zz["top_y"]) > float(z0["top_y"]):
				z0 = zz
		var b0: Vector3 = z0["base"]
		var o0: Vector3 = z0["out"]
		await place(b0 + o0 * 2.4 + Vector3.UP * 0.05 + o0.cross(Vector3.UP) * 1.5, b0 + Vector3.UP * 3.0, 0.15)
		await shot("10_ladder")
		_done = true
		return
	await place(TowerFloors.door_pos(tw, 14.0) + Vector3(0, 0, 0), TowerFloors.door_pos(tw, -3.0) + Vector3.UP * 9.0, 0.25)
	await frames(30)
	await shot("01_street")
	await place(TowerFloors.at(tw, iu * 0.5 + 2.0, iv - 1.5, 0.05), TowerFloors.at(tw, 0.7, TowerFloors.SHAFT_W, 1.0))
	await shot("02_ground_shop")
	for k in range(1, lv.size() - 1):
		await place(TowerFloors.at(tw, 1.5, TowerFloors.SHAFT_W + 1.4, lv[k] + 0.05), TowerFloors.at(tw, iu * 0.6, iv, lv[k] + 1.2), -0.05)
		await shot("%02d_floor%d" % [2 + k, k])
	await place(TowerFloors.at(tw, 1.0, TowerFloors.SHAFT_W + 1.0, lv[1] + 0.05), TowerFloors.at(tw, 6.0, 1.95, (lv[1] + lv[2]) * 0.5), -0.02)
	await shot("08_stairwell")
	await place(TowerFloors.at(tw, 1.0, 5.6, H + 0.05), TowerFloors.at(tw, 6.0, 0.0, H + 1.5), -0.05)
	await shot("09_terrace")
	var z := {}
	for zz: Dictionary in tf._zones:
		if z.is_empty() or float(zz["top_y"]) > float(z["top_y"]):
			z = zz
	var zb: Vector3 = z["base"]
	var zo: Vector3 = z["out"]
	await place(zb + zo * 2.4 + Vector3.UP * 0.05 + zo.cross(Vector3.UP) * 1.5, zb + Vector3.UP * 3.0, 0.15)
	await shot("10_ladder")
	await place(zb - zo * 2.0 + Vector3(0, float(z["top_y"]) - zb.y + 0.05, 0), zb - zo * 2.0 + zo.rotated(Vector3.UP, 0.6) * 40.0 + Vector3(0, float(z["top_y"]) - zb.y - 6.0, 0), -0.1)
	await shot("11_upper_roof_view")
	# a block tower's glowing door (walk-in) and a warehouse hall
	var bt: Dictionary = {}
	var bd := INF
	for t in tf.towers:
		if not t.has("h") and TowerFloors.door_pos(t).distance_to(Game.SPAWN) < bd:
			bd = TowerFloors.door_pos(t).distance_to(Game.SPAWN)
			bt = t
	await place(TowerFloors.door_pos(bt, 8.0), TowerFloors.door_pos(bt, -2.0) + Vector3.UP * 2.0)
	await shot("12_tower_glowing_door")
	var wh := tf.nearest(Game.SPAWN, 0.0, &"warehouse")
	var wiu := TowerFloors.inner_u(wh)
	var wiv := TowerFloors.inner_v(wh)
	await place(TowerFloors.at(wh, TowerFloors.door_u(wh), wiv - 1.0, 0.05), TowerFloors.at(wh, wiu * 0.7, 3.0, 1.0))
	await shot("13_warehouse_hall")
	var wl := TowerFloors.levels_of(wh["lot"])
	await place(TowerFloors.at(wh, 1.5, TowerFloors.SHAFT_W + 1.4, wl[1] + 0.05), TowerFloors.at(wh, wiu * 0.6, wiv, wl[1] + 1.2), -0.05)
	await shot("14_warehouse_floor1")
	_done = true
