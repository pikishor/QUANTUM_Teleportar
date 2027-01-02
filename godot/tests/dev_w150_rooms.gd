extends RefCounted
## w150-rooms capture: every kind of building from the play camera at 844x390 (HUD on), street door, street floor and an upper floor. Env SHOT_DIR, KINDS (comma list),
## USE (comma list of USE-room types). Not part of the suite. Run: xvfb-run -a godot --path . res://tests/runner.tscn -- --test=res://tests/dev_w150_rooms.gd --quality=0|2
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var dir := ""
var pre := ""


func run(h: Node) -> void:
	dir = OS.get_environment("SHOT_DIR")
	pre = "old_" if OS.get_environment("W150I_OLD") == "1" else ""
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	TowerFloors.threaded = false
	RenderingServer.render_loop_enabled = false          # drawn only for the shots (needs --fixed-fps); this sandbox has no GPU
	await L.start(h)
	pre += "q%d_" % Game.quality
	var tf := TowerFloors.instance
	tf.towers.clear()
	tf._collect()
	var kinds := OS.get_environment("KINDS")
	if OS.get_environment("HOUR") != "" and Game.world is City and (Game.world as City).day_night != null:
		(Game.world as City).day_night.frozen = true
		(Game.world as City).day_night.set_hour(float(OS.get_environment("HOUR")))
	for kn: String in (kinds.split(",", false) if kinds != "" else PackedStringArray()):
		var tw := tf.nearest(Game.SPAWN, 0.0, StringName(kn))
		if tw.is_empty():
			print("no tower of kind ", kn)
			continue
		await _tower(kn, tw)
	var use := OS.get_environment("USE")
	for tp: String in (use.split(",", false) if use != "" else PackedStringArray()):
		await _use(StringName(tp))
	await L.finish()


func _look(pos: Vector3, yaw: float, pitch := -0.14) -> void:
	L.p.teleport_to(pos)
	L.p.yaw = yaw
	L.p.rotation.y = yaw
	L.p.camera_rig.reset_view(yaw, pitch)
	L.p.camera_rig.snap()
	await L.f(40)
	L.p.camera_rig.reset_view(yaw, pitch)
	await L.f(4)


func _shot(name: String) -> void:
	if OS.get_environment("HOUR") != "" and Game.world is City and (Game.world as City).day_night != null:
		print("HOUR was ", (Game.world as City).day_night.hour, " night ", DayNight.night_now)
		(Game.world as City).day_night.set_hour(float(OS.get_environment("HOUR")))
	RenderingServer.render_loop_enabled = true
	await L.f(6)
	await RenderingServer.frame_post_draw
	L.host.get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [dir, pre, name])
	print("SHOT ", pre, name)
	RenderingServer.render_loop_enabled = false


func _tower(kn: String, tw: Dictionary) -> void:
	var tf := TowerFloors.instance
	var door := TowerFloors.door_pos(tw, 3.5)
	var inside := TowerFloors.door_pos(tw, -1.2)
	var yaw := Lib.yaw_to(door, inside)
	await L.tp(door, yaw)
	await L.f(30)
	await _shot(kn + "_0street")
	tf.open(tw)
	await _look(TowerFloors.door_pos(tw, -3.6), yaw)
	await _shot(kn + "_1ground")
	var du := TowerFloors.door_u(tw)
	var iv := TowerFloors.inner_v(tw)
	var iu := TowerFloors.inner_u(tw)
	var lv := tf._levels
	var p2 := TowerFloors.at(tw, du - 0.4, iv - 2.0, 0.05)
	await _look(p2, Lib.yaw_to(p2, TowerFloors.at(tw, du + 4.5, iv - 5.5)))
	await _shot(kn + "_1desk")
	var p3 := TowerFloors.at(tw, du, iv * 0.45, 0.05)
	await _look(p3, Lib.yaw_to(p3, TowerFloors.at(tw, 1.0, iv - 2.0)))
	await _shot(kn + "_1lounge")
	var k := mini(1, lv.size() - 2)
	var hall := TowerFloors.at(tw, 1.6, TowerFloors.SHAFT_W + 1.5, lv[k] + 0.05)
	await _look(hall, Lib.yaw_to(hall, TowerFloors.at(tw, iu, TowerFloors.SHAFT_W + 1.3)))
	await _shot(kn + "_2hall")
	# into the doorway of a street-side room and of the room before it
	var nroom := clampi(int(iu / 6.5), 2, 5)
	var g := iu / nroom * 1.5
	var cv := iv - minf(7.0, iv - TowerFloors.SHAFT_W - 5.0)
	var room := TowerFloors.at(tw, g, cv + 2.4, lv[k] + 0.05)
	await _look(room, Lib.yaw_to(room, TowerFloors.at(tw, g - 2.2, iv)))
	await _shot(kn + "_2room_a")
	await _look(room, Lib.yaw_to(room, TowerFloors.at(tw, g + 2.2, iv)))
	await _shot(kn + "_2room_b")
	var mid := TowerFloors.at(tw, g, cv - 4.0, lv[k] + 0.05)
	await _look(mid, Lib.yaw_to(mid, TowerFloors.at(tw, g - 2.5, cv)))
	await _shot(kn + "_2mid")
	print("DRAWS %s %d prims %d" % [kn, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	var t0 := Time.get_ticks_usec()
	tf._build_mesh()
	print("BUILD ms %.1f verts %d" % [(Time.get_ticks_usec() - t0) / 1000.0, tf._v.size()])
	tf.close()


func _use(type: StringName) -> void:
	var gp := InteriorGameplay.instance
	gp.test_doors = [{"id": 900000 + type.hash() % 1000, "type": type, "pos": Game.SPAWN, "normal": Vector3.BACK, "yaw": 0.0, "face_yaw": PI, "wall": Game.SPAWN, "name": String(type)}]
	await L.tp(Game.SPAWN, 0.0)
	if not gp.enter(gp.test_doors[0], true):
		print("cannot enter ", type, " ", gp.block_reason())
		return
	await L.f(20)
	var it: Interior = gp.interior as Interior
	var p := it.plan
	var r0: Rect2 = p.rooms[0]["rect"]
	await _look(it.origin + p.entry, p.entry_yaw)
	await _shot(String(type) + "_1ground")
	await _look(it.origin + Vector3(r0.position.x + 1.2, 0.05, r0.end.y - 1.2), atan2(r0.size.x, r0.size.y))
	await _shot(String(type) + "_2corner")
	var r1: Rect2 = p.rooms[p.rooms.size() - 1]["rect"]
	var c := r1.get_center()
	await _look(it.origin + Vector3(c.x + r1.size.x * 0.3, 0.05, c.y + r1.size.y * 0.3), atan2(r1.size.x, r1.size.y))
	await _shot(String(type) + "_3back")
	if not p.galleries.is_empty():
		var g: Dictionary = p.galleries[0]
		var at := it.origin + Vector3(r0.get_center().x - float(g["side"]) * r0.size.x * 0.2, 0.05, r0.get_center().y + 1.5)
		await _look(at, Lib.yaw_to(at, it.origin + Vector3(float(g["x"]), 0.0, (float(g["z0"]) + float(g["z1"])) * 0.5)), -0.02)
		await _shot(String(type) + "_4gallery")
		var up := it.origin + Vector3(float(g["x"]) + float(g["side"]) * 0.9, InteriorPlan.DECK_Y + 0.05, (float(g["a"]) + float(g["b"])) * 0.5)
		await _look(up, Lib.yaw_to(up, it.origin + Vector3(r0.get_center().x, 0.0, r0.get_center().y)), -0.3)
		await _shot(String(type) + "_5up")
	print("DRAWS %s %d prims %d" % [type, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	gp.leave(true)
	await L.f(10)
