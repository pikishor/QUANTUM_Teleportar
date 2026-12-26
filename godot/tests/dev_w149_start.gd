extends RefCounted
## w149 integration, a TOOL (not a test): the real start of the game on a real renderer. Boots main.tscn to the title, presses PLAY or FREE ROAM with a real finger on a new
## profile, and reports the clock, weather, draws / triangles, memory and the times; saves a frame of the first view and of four headings.
##   env START_MODE=new|free   START_OUT=/path/prefix (PNG)
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --rendering-method mobile --fixed-fps 30 --resolution 844x390 --path . res://tests/runner.tscn -- \
##     --test=res://tests/dev_w149_start.gd --quality=N
const TIMEOUT_SECONDS := 140.0
var host: Node


func frames(n: int) -> void:
	for i in n:
		await host.get_tree().process_frame


func finger_at(pos: Vector2) -> void:
	var at: Vector2 = host.get_tree().root.get_final_transform() * pos
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 3
		e.position = at
		e.pressed = down
		Input.parse_input_event(e)
		await frames(3)


func mem() -> String:
	var rs := RenderingServer
	return "static=%.0fMB video=%.0fMB tex=%.0fMB buf=%.0fMB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		rs.get_rendering_info(rs.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0]


func report(tag: String) -> void:
	var vp := host.get_viewport()
	var s := PerfProbe.snapshot(vp)
	var dn: Object = (Game.world as City).day_night
	printerr("START %s q=%d clock=%s weather=%s state=%s draws=%d prims=%d total_draws=%d total_prims=%d %s" % [tag, Game.quality, DayNight.clock_text(dn.hour), Weather.current, Game.state,
		s["draws"], s["prims"], s["total_draws"], s["total_prims"], mem()])


func shot(tag: String) -> void:
	var out := OS.get_environment("START_OUT")
	if out != "":
		await RenderingServer.frame_post_draw
		host.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, tag])


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	Game.force_touch = true
	Game.autostart = false
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://save.cfg.old", "user://map.cfg", "user://interiors.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var free := OS.get_environment("START_MODE") == "free"
	var t0 := Time.get_ticks_msec()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	while (Game.state != &"menu" or main.get_children().any(func(n: Node) -> bool: return n is LoadingOverlay)) and Time.get_ticks_msec() - t0 < 120000:
		await frames(1)
	await frames(2)
	var t_title := Time.get_ticks_msec() - t0
	printerr("START title after %d ms %s" % [t_title, mem()])
	await frames(30)
	var hud := host.get_tree().root.find_child("Hud", true, false) as Hud
	hud._layout_key = ""
	hud._ensure_layout()
	var want: StringName = &"freeroam" if free else &"deploy"
	var at := Vector2.INF
	for b: Dictionary in hud.buttons:
		if b["id"] == want:
			at = (b["rect"] as Rect2).get_center()
	var t1 := Time.get_ticks_msec()
	await finger_at(at)
	while Game.state == &"menu" and Time.get_ticks_msec() - t1 < 60000:
		await frames(1)
	await frames(1)
	printerr("START first picture %d ms after the finger (%d ms from launch), state %s" % [Time.get_ticks_msec() - t1, Time.get_ticks_msec() - t0, Game.state])
	await frames(60)
	report("first_seconds")
	await shot("a_first")
	if Game.state == &"cutscene":                          # the intro: one finger skips it
		await finger_at(host.get_viewport().get_visible_rect().size * 0.5)
		var t2 := Time.get_ticks_msec()
		while Game.state != &"play" and Time.get_ticks_msec() - t2 < 30000:
			await frames(1)
	printerr("START in control %d ms after the first finger, state %s" % [Time.get_ticks_msec() - t1, Game.state])
	await frames(60)
	report("play")
	await shot("b_play")
	await frames(180)
	report("play_8s")
	await shot("b_play_8s")
	var p := Game.player as Player
	for hh: String in OS.get_environment("START_HOURS").split(",", false):
		(Game.world as City).day_night.set_hour(float(hh))
		await frames(30)
		report("hour_%s" % hh)
		await shot("h%s" % hh.replace(".", "_"))
	if OS.get_environment("START_HOURS") != "":
		TestLib.check(true, "hours shot")
		return
	for k in 4:
		p.camera_rig.reset_view(-PI * 0.5 + PI * 0.5 * float(k), -0.1)
		await frames(24)
		report("heading_%d" % k)
		await shot("c_heading%d" % k)
	printerr("START end %s" % mem())
	TestLib.check(true, "start measured")
