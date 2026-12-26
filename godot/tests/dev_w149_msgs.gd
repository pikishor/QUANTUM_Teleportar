extends RefCounted
## w149 integration, a TOOL: what the first 40 s of a new profile say (START_MODE=new|free): every toast, the XP, the credits, the tier notice.
const TIMEOUT_SECONDS := 140.0
var host: Node


func frames(n: int) -> void:
	await TestLib.frames(host, n)


func finger_at(pos: Vector2) -> void:
	var at: Vector2 = host.get_tree().root.get_final_transform() * pos
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 3
		e.position = at
		e.pressed = down
		Input.parse_input_event(e)
		await frames(3)


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	Game.force_touch = true
	Game.autostart = false
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://save.cfg.old", "user://map.cfg", "user://interiors.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	h.get_window().size = Vector2i(844, 390)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await frames(40)
	var t0 := Time.get_ticks_msec()
	Game.message.connect(func(text: String, secs: float) -> void:
		var pr := Game.progress as Progress
		printerr("MSG %.1f s state=%s xp=%d lv=%d cr=%d  [%s] %.1f" % [(Time.get_ticks_msec() - t0) / 1000.0, Game.state, SkillTree.xp, SkillTree.level(), pr.credits, text, secs]))
	var hud := host.get_tree().root.find_child("Hud", true, false) as Hud
	hud._layout_key = ""
	hud._ensure_layout()
	var want: StringName = &"freeroam" if OS.get_environment("START_MODE") == "free" else &"deploy"
	for b: Dictionary in hud.buttons:
		if b["id"] == want:
			await finger_at((b["rect"] as Rect2).get_center())
	await frames(30)
	if Game.state == &"cutscene":
		await finger_at(host.get_viewport().get_visible_rect().size * 0.5)
	var pr := Game.progress as Progress
	for i in 40:
		await frames(60)
		if i % 8 == 0:
			printerr("AT %.0f s state=%s xp=%d lv=%d cr=%d heat=%.1f obj=[%s]" % [(Time.get_ticks_msec() - t0) / 1000.0, Game.state, SkillTree.xp, SkillTree.level(), pr.credits, Game.heat, hud.objective_text()])
	TestLib.check(true, "done")
	main.queue_free()
	await frames(2)
