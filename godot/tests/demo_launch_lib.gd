extends RefCounted
## w149-freedom: launches EVERY entry of some catalogue groups of the demo in the real scene and asks the game whether it really runs (not only whether a status line came back).
## Used by test_w149_demo_launch_*.gd (split so each stays short). An entry that is dead, locked or does not start is named.

var h: Node
var main: Node
var prog: Progress
var p: Player
var m: Missions
var bad: PackedStringArray = []
var n := 0


func frames(k: int) -> void:
	await TestLib.frames(h, k)


func until(cond: Callable, k: int) -> bool:
	while k > 0 and not cond.call():
		await frames(1)
		k -= 1
	return cond.call()


func begin(host: Node) -> bool:
	h = host
	Sfx.muted = true
	TestMode.reset_toggles()
	DemoMode.active = false
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await frames(20)
	prog = Game.progress as Progress
	prog.path = "user://test_w149_launch_%d.cfg" % OS.get_process_id()
	Game.state = &"menu"
	await frames(2)
	var ok := DemoMode.enter()
	await frames(10)
	p = Game.player as Player
	m = Game.missions as Missions
	TestLib.check(ok and DemoMode.active and Game.state == &"play", "the demo starts")
	return ok


func finish() -> void:
	DemoMode.quit()
	await frames(4)
	for f in [prog.path]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	prog.path = Progress.DEFAULT_PATH
	main.queue_free()
	await frames(4)
	Game.state = &"menu"
	Sfx.muted = false


func _runs(kind: StringName, id: Variant) -> bool:
	match kind:
		&"chapter", &"setpiece", &"sequel":
			return m.campaign.is_running()
		&"side":
			return m.sides.active
		&"activity":
			return DemoMode._activities().active == StringName(id)
		&"boss":
			if StringName(id) == &"contract":
				return bool(m.contracts.is_active())
			for e: Drone in (Game.enemies as EnemyManager).list:
				if is_instance_valid(e) and not e.dead and e.type == StringName(id):
					return true
			return false
		&"contract":
			return bool(m.contracts.is_active())
		&"interior":
			return InteriorGameplay.active
		&"event":
			if String(id).begins_with("street:"):                          # w149: the street's happenings run as StreetHappenings' event
				var sh: Object = (Game.player as Node).get_tree().root.find_child("StreetHappenings", true, false)          # (by name: this library also loads on the code from before them)
				return sh != null and not (sh.get("event") as Dictionary).is_empty() and (sh.get("event") as Dictionary)["kind"] == StringName(String(id).trim_prefix("street:"))
			return true
		&"chase":
			return m.chases.is_running()
		&"stealth":
			return m.stealth.is_running()
		&"heist":
			return m.heists.is_running()
		&"arena":
			return m.arena.is_running()
		&"companion":
			return (Companion.current != null and bool(Companion.current.get(&"active"))) == (StringName(id) == &"recruit")
		&"story", &"job":
			return m.board.state == &"running" and m.campaign.is_running()
		&"weapon":
			return p.weapon.current == StringName(id)
	return true


## Every entry of the groups `kinds`; `from`/`to` cut a long group in shares (0..1).
func launch_all(kinds: Array, from := 0.0, to := 1.0) -> void:
	var missing := kinds.duplicate()
	for g: Dictionary in DemoMode.catalog():
		if (g["items"] as Array).size() > 0:
			missing.erase(g["kind"])
	TestLib.check(missing.is_empty(), "the demo's catalogue has all of %s (missing: %s)" % [str(kinds), str(missing)])          # (a page that was gone passed: nothing of it was asked)
	for g: Dictionary in DemoMode.catalog():
		if not kinds.has(g["kind"]):
			continue
		var items: Array = g["items"]
		var ok_n := 0
		var a := int(ceilf(float(items.size()) * from))
		var b := int(ceilf(float(items.size()) * to))
		for i in range(a, b):
			var it: Dictionary = items[i]
			n += 1
			Game.state = &"play"
			await frames(2)
			var st := DemoMode.launch(g["kind"], it["id"])
			var ran := await until(func() -> bool: return _runs(g["kind"], it["id"]), 90)
			if st != "" and ran:
				ok_n += 1
			else:
				bad.append("%s / %s (%s%s)" % [g["title"], it["label"], "no status" if st == "" else st, "" if ran else ", does not run"])
				print("  DEAD  ", bad[bad.size() - 1])
			await frames(3)
		TestLib.check(ok_n == b - a, "%s: %d of %d entries start and run" % [g["title"], ok_n, b - a])
