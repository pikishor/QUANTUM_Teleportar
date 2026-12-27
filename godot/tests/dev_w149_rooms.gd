extends RefCounted
## Look-dev tool (not a test of anything): every interior kind on the REAL composed game, one frame from the player's camera and one from a high corner, plus draws / triangles
## inside. ROOMS_OUT=<dir> ROOMS_Q=0|1|2 ROOMS=type,type (default all city and country types). Run rendered at 844x390 through tests/runner.tscn.

const TIMEOUT_SECONDS := 140.0

var host: Node


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	var out := OS.get_environment("ROOMS_OUT")
	if out == "":
		out = "user://rooms"
	DirAccess.make_dir_recursive_absolute(out)
	var q := int(OS.get_environment("ROOMS_Q")) if OS.get_environment("ROOMS_Q") != "" else 1
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 20)
	Game.set_tier_index(q + 1)
	await TestLib.frames(host, 4)
	var ig := InteriorGameplay.instance
	var types: Array = []
	if OS.get_environment("ROOMS") != "":
		for s in OS.get_environment("ROOMS").split(","):
			types.append(StringName(s))
	else:
		types.append_array(InteriorData.TYPES)
		types.append_array(InteriorCountry.TYPES)
	var cam := Camera3D.new()
	cam.fov = 74.0
	host.add_child(cam)
	var vp := host.get_viewport()
	for t: StringName in types:
		var t0 := Time.get_ticks_msec()
		var msg := ig.test_enter(t)
		if ig.interior == null:
			printerr("ROOM %s: %s" % [t, msg])
			continue
		var p := Game.player as Player
		p.invuln = 60.0
		await TestLib.frames(host, 8)
		var room := ig.interior as Interior
		var shot := OS.get_environment("ROOMS_VIEWS")
		var plan: InteriorPlan = room.plan if room != null else null
		if shot == "" or shot.contains("play"):
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_play.png" % [out, t])
		if plan != null:
			var s := PerfProbe.snapshot(vp)
			var r0: Rect2 = plan.rooms[0]["rect"]
			var h0: float = plan.rooms[0]["h"]
			var c := r0.get_center()
			var o: Vector3 = InteriorGameplay.ORIGIN
			cam.make_current()
			cam.global_position = o + Vector3(r0.end.x - 0.5, minf(h0 - 0.45, 3.1), r0.end.y - 0.5)
			cam.look_at(o + Vector3(c.x - r0.size.x * 0.12, 0.7, c.y - r0.size.y * 0.12))
			await TestLib.frames(host, 3)
			await RenderingServer.frame_post_draw
			if shot == "" or shot.contains("corner"):
				vp.get_texture().get_image().save_png("%s/%s_corner.png" % [out, t])
			var s2 := PerfProbe.snapshot(vp)
			var st := room.stats()
			printerr("ROOM %s q%d rooms=%d mesh_tris=%d props=%d | play draws=%d prims=%d total_d=%d total_p=%d | corner total_d=%d total_p=%d | %d ms" % [t, q, plan.rooms.size(), int(st["tris"]), int(st["props_drawn"]),
					s["draws"], s["prims"], s["total_draws"], s["total_prims"], s2["total_draws"], s2["total_prims"], Time.get_ticks_msec() - t0])
		p.camera_rig.camera.make_current()
		ig.leave(true)
		await TestLib.frames(host, 2)
	TestLib.check(true, "rooms shot")
