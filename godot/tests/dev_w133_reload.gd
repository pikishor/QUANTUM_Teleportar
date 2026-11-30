extends RefCounted
## w133-fixes discovery probe (logic level, NOT a check): every weapon fired dry, auto reload, manual reload, swap mid-reload. Prints FAIL lines per weapon.
const TIMEOUT_SECONDS := 140
var host: Node

func run(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 10)
	Game.state = &"play"
	var prog := Game.progress as Progress
	prog.autosave_enabled = false
	DemoMode._grant_all(prog)
	var pw := (Game.player as Player).weapon
	var fails := {}
	var dt := 1.0 / 30.0
	var n := 0
	var only := OS.get_environment("RL_ONLY")
	for id: StringName in WeaponDefs.IDS:
		if only != "" and not String(id).contains(only):
			continue
		n += 1
		var d: Dictionary = WeaponDefs.def(id)
		var kind := String(d["kind"])
		if kind == "melee":
			continue
		pw.switch_to(id, true)
		pw.swap_t = 0.0
		pw.fire_t = 0.0
		var why: Array[String] = []
		var mag := pw.mag
		var t := 0
		var reloaded := false
		var empt := false
		while t < 3000:
			pw.tick(dt, true, false, false, false)
			if kind == "charge" and t % 40 == 39:
				pw.tick(dt, false, false, false, false)
			t += 1
			if pw.ammo <= 0:
				empt = true
			if empt and pw.reload_t > 0.0:
				reloaded = true
				break
			if pw.current != id:
				break
		if not empt:
			why.append("never empty (ammo %d/%d after %d ticks, heat %.2f over %s)" % [pw.ammo, mag, t, pw.heat, str(pw.overheated)])
		elif pw.current != id:
			why.append("swapped away when dry (reserve %d)" % pw.reserve)
		elif not reloaded:
			why.append("no auto reload when dry (reserve %d reload_t %.2f)" % [pw.reserve, pw.reload_t])
		else:
			var t2 := 0
			while pw.reload_t > 0.0 and t2 < 600:
				pw.tick(dt, false, false, false, false)
				t2 += 1
			if pw.ammo != pw.mag:
				why.append("after auto reload ammo %d/%d (reserve %d)" % [pw.ammo, pw.mag, pw.reserve])
		# manual reload with a partial magazine
		pw.reload_t = 0.0
		pw.ammo = maxi(0, pw.mag - 1) if pw.mag > 1 else 0
		if pw.reserve == 0:
			pw.reserve = 5
		pw.tick(dt, false, true, false, false)
		if pw.reload_t <= 0.0:
			why.append("RELOAD press with %d/%d does not start (reserve %d swap %.2f)" % [pw.ammo, pw.mag, pw.reserve, pw.swap_t])
		# swap mid reload and back
		var other: StringName = &"carbine" if id != &"carbine" else &"scatter"
		pw.switch_to(other, true)
		pw.switch_to(id, true)
		pw.swap_t = 0.0
		var a0 := pw.ammo
		pw.tick(dt, false, true, false, false)
		if a0 < pw.mag and pw.reload_t <= 0.0:
			why.append("after swap mid reload RELOAD does not start (%d/%d)" % [a0, pw.mag])
		var t3 := 0
		while pw.reload_t > 0.0 and t3 < 600:
			pw.tick(dt, false, false, false, false)
			t3 += 1
		if pw.ammo != pw.mag:
			why.append("after swap+reload ammo %d/%d" % [pw.ammo, pw.mag])
		if not why.is_empty():
			fails[id] = why
			print("RLFAIL %s (%s, %s, mag %d res %d): %s" % [id, kind, WeaponDefs.class_of(id), mag, int(d["reserve"]), "; ".join(why)])
		pw.reset()
		await host.get_tree().process_frame
	print("RLSUM weapons %d fails %d" % [n, fails.size()])
	Game.state = &"menu"
	main.queue_free()
	await TestLib.frames(host, 2)
