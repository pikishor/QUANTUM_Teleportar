extends RefCounted
## w145 DEV PROBE (not a suite test): where "Parameter material is null" comes from. Headless reproduces it (the Dummy renderer logs it too). An OS logger notes the step and
## the script backtrace of every such error: the boot frames one by one, then EnemyManager's enemies freed one at a time.
const TIMEOUT_SECONDS := 200


class ErrLog extends Logger:
	var n := 0
	var step := ""
	var rows: Array[String] = []
	func _log_error(function: String, _fi: String, _l: int, code: String, rationale: String, _e: bool, _t: int, bt: Array[ScriptBacktrace]) -> void:
		if function.begins_with("material_") or code.contains("material") or rationale.contains("material"):
			n += 1
			var s := ""
			for b in bt:
				s += b.format(2)
			rows.append("[%s] %s %s | %s" % [step, function, code, s])
	func _log_message(_m: String, _e: bool) -> void:
		pass


func _f(h: Node, n: int) -> void:
	for i in n:
		await h.get_tree().physics_frame
		await h.get_tree().process_frame


func run(h: Node) -> void:
	var lg := ErrLog.new()
	OS.add_logger(lg)
	Sfx.muted = true
	Game.force_touch = true
	lg.step = "instantiate"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	lg.step = "add_child"
	h.add_child(main)
	for i in 20:
		lg.step = "frame %d" % i
		await _f(h, 1)
	Game.state = &"play"
	var mgr := Game.enemies as EnemyManager
	lg.step = "patrol clear"
	mgr.patrol_groups().clear()
	await _f(h, 2)
	lg.step = "mgr.clear"
	if OS.get_environment("D_ONE") == "1":                 # one enemy at a time through the manager's own remove path
		for e: Variant in (mgr.get("list") as Array).duplicate():
			if is_instance_valid(e):
				lg.step = "remove %s" % (e as Node).name
				(e as Node).queue_free()
				await _f(h, 2)
	mgr.clear()
	await _f(h, 2)
	lg.step = "encounters off"
	if Encounters.current != null:
		Encounters.current.enabled = false
	await _f(h, 2)
	lg.step = "near traffic reset"
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
		NearTraffic.instance.count = 0
		NearTraffic.instance.reset()
	await _f(h, 2)
	lg.step = "road traffic reset"
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
		RoadTraffic.instance.reset()
	await _f(h, 2)
	lg.step = "play 30 frames"
	await _f(h, 30)
	for q: int in [0, 1, 2, 0]:
		lg.step = "set_quality %d" % q
		Game.set_quality(q)
		lg.step = "after set_quality %d" % q
		await _f(h, 6)
	lg.step = "root size"
	h.get_tree().root.size = Vector2i(844, 390)
	await _f(h, 6)
	lg.step = "hero mode + alien world"
	WeaponDefs.hero_mode = true
	var w := AlienWorld.instance
	if w != null:
		w.enabled = true
		w.force_active = true
	await _f(h, 40)
	WeaponDefs.hero_mode = false
	lg.step = "main free"
	Game.state = &"menu"
	Game.force_touch = false
	main.queue_free()
	await _f(h, 3)
	OS.remove_logger(lg)
	print("material errors: ", lg.n)
	for r in lg.rows:
		print("  ", r.substr(0, 900))
	TestLib.check(true, "probe done")
