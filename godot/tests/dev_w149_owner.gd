extends RefCounted
## w149 integration, a TOOL: the owner's first ten minutes by finger, a frame at every step. OWNER_OUT=<dir>, --quality=N. Run under xvfb with tests/runner.tscn.
const TIMEOUT_SECONDS := 140.0
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var host: Node


func shot(name: String) -> void:
	await a.frames(6)
	await RenderingServer.frame_post_draw
	host.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OWNER_OUT"), name])
	var s := PerfProbe.snapshot(host.get_viewport())
	printerr("OWNER %s state=%s draws=%d total_draws=%d total_prims=%d" % [name, Game.state, s["draws"], s["total_draws"], s["total_prims"]])


func menu(id: StringName) -> bool:
	var hud := host.get_tree().get_first_node_in_group(&"hud") as Hud
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			await a.tap((b["rect"] as Rect2).get_center())
			await a.frames(8)
			return true
	printerr("OWNER no button %s: %s" % [id, str(hud.buttons.map(func(x: Dictionary) -> Variant: return x["id"]))])
	return false


func flick(v: Vector2) -> void:
	var c := a.centre_of(a.hud_button("snake_blast"))
	a.finger_down(c)
	for k in 4:                                  # a quick thumb: the software renderer's frames are slower than a flick
		a.finger_move(c + v * 20.0 * float(k + 1))
	a.finger_up()
	await a.pframes(4)


func run(h: Node) -> void:
	host = h
	a = Audit.new()
	a.quiet = true
	DirAccess.make_dir_recursive_absolute(OS.get_environment("OWNER_OUT"))
	if not await a.boot(h, "w149owner"):
		printerr("OWNER boot failed")
		return
	Game.state = &"menu"
	await a.frames(20)
	await shot("01_title")
	await menu(&"menu_gear")
	await shot("02_extras")
	await menu(&"demo")
	await a.frames(60)
	await shot("03_demo_start")
	var dp := host.get_tree().get_first_node_in_group(&"demo_panel") as DemoPanel
	await a.tap(dp.entry_rect().get_center())
	await a.frames(10)
	await shot("04_demo_menu")
	var tabs: Array = dp._tab_rects()
	var names: Array = dp.TABS
	await a.tap((tabs[names.find("CAPABILITIES")] as Rect2).get_center())
	await a.frames(10)
	await shot("05_capabilities")
	await a.tap(dp._close_rect().get_center())
	await a.frames(30)
	if Encounters.current != null:
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()
	await a.frames(30)
	await shot("06_play_in_demo")
	await flick(Vector2.LEFT)
	await a.frames(12)
	await shot("07_snake_ring")
	var tc := host.get_tree().root.find_children("*", "TouchControls", true, false)[0] as TouchControls
	var sb := SnakeBlasts.instance
	var at := Vector2.INF
	for i in tc.wheel.items.size():
		if StringName(str((tc.wheel.items[i] as Dictionary)["id"])) == &"sp_venom":
			at = tc.wheel.item_centre(i)
	if at != Vector2.INF:
		await a.tap(at)
		await a.pframes(4)
	printerr("OWNER species now %s" % sb.species)
	await shot("08_venom")
	for k in SnakeBlasts.SPECIES.size():
		var id: StringName = SnakeBlasts.SPECIES[k]
		await flick(Vector2.LEFT)
		await a.frames(8)
		var p := Vector2.INF
		for i in tc.wheel.items.size():
			if StringName(str((tc.wheel.items[i] as Dictionary)["id"])) == id:
				p = tc.wheel.item_centre(i)
		if p == Vector2.INF:
			printerr("OWNER type %s not on the ring" % id)
			continue
		await a.tap(p)
		await a.pframes(4)
		var pl := Game.player as Player
		pl.camera_rig.reset_view(pl.yaw, -0.45)
		await a.frames(10)
		var laid: int = SnakeSpecies.instance.webs.laid
		await flick(Vector2.RIGHT)
		await a.frames(10)
		printerr("OWNER web %s: species %s laid %d" % [id, sb.species, SnakeSpecies.instance.webs.laid - laid])
		if k < 3 or id == &"sp_void" or id == &"sp_venom":
			await shot("09_web_%s" % id)
	DemoMode.quit()
	await a.frames(20)
	Game.state = &"menu"
	await a.frames(10)
	await shot("10_title_again")
	TestLib.check(true, "walked")
