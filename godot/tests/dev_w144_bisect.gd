extends RefCounted
## w144-polish DEV PROBE (not a suite test): finds the node whose free logs "Parameter material is null". Boots the phone scene, plays the blast-proof moments (a sedan blown into
## a burning husk by a tank shell and a quantum bomb), then frees main's subtree (then the autoloads' children) ONE NODE AT A TIME, deepest first, and reads an OS logger after
## each free: the renderer logs the error inside the free (the instance is updated before it is deleted).

const TIMEOUT_SECONDS := 600
const Audit := preload("res://tests/touch_audit_lib.gd")


class ErrLog extends Logger:
	var n := 0
	func _log_error(function: String, _fi: String, _l: int, code: String, rationale: String, _e: bool, _t: int, _bt: Array[ScriptBacktrace]) -> void:
		if function.begins_with("material_") or code.contains("\"material\"") or rationale.contains("\"material\""):      # ERR_FAIL_NULL puts its text in `code`
			n += 1
	func _log_message(_m: String, _e: bool) -> void:
		pass


var lg: ErrLog
var hits: Array[String] = []


func _mats(n: Node) -> String:
	var out: Array[String] = []
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		if g.material_override:
			out.append("override %s %s" % [g.material_override.get_class(), g.material_override.resource_path])
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var m := (n as MeshInstance3D).mesh
		out.append("mesh %s %s surfaces %d" % [m.get_class(), m.resource_path, m.get_surface_count()])
	return ", ".join(out)


func _free_post(n: Node) -> void:
	for c in n.get_children():
		_free_post(c)
	var path: String = str(n.get_path()) if n.is_inside_tree() else String(n.name)
	var info: String = "%s %s script %s %s" % [path, n.get_class(), (n.get_script().resource_path if n.get_script() else "-"), _mats(n)]
	var e0 := lg.n
	n.free()
	if lg.n > e0:
		hits.append("%d errors freeing %s" % [lg.n - e0, info])


func run(h: Node) -> void:
	lg = ErrLog.new()
	OS.add_logger(lg)
	var A := Audit.new()
	var ok := await A.boot(h, "w144bis")
	TestLib.check(ok, "boot")
	var p := Game.player as Player
	TestMode.god = true
	var vm := Game.vehicles as VehicleManager
	var fwd := -Game.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var spot := p.global_position + fwd * 18.0
	for id: StringName in [&"ord_tank_he", &"ord_bomb_dumb", &"la_rocket", &"ord_air_qbomb"]:
		vm._fixed_n += 1
		vm.spawn_parked(&"sedan", spot + fwd.cross(Vector3.UP) * 5.0, 0.0)
		vm._count_fixed()
		await A.frames(5)
		AirArms.ensure_blast(id)
		BlastTable.apply(id, spot, p, {"by_hero": true})
		await h.get_tree().create_timer(4.0, false).timeout
	print("BISECT errors during play: %d" % lg.n)
	var main := A.main as Node
	if OS.get_environment("D_BULK") != "":
		# bulk mode: go to the node D_BULK names under main ("." = main) and free its children ONE SUBTREE AT A TIME with queue_free (the way the scene goes), reading the logger after each
		var target: Node = main if OS.get_environment("D_BULK") == "." else main.get_node_or_null(OS.get_environment("D_BULK"))
		print("BISECT bulk under %s (%d children)" % [target, target.get_child_count() if target else -1])
		if target != null:
			if target != main:
				target.process_mode = Node.PROCESS_MODE_DISABLED     # its own _process would use the children freed under it (a probe artifact: signal 11 in EnemyManager.marks.refresh)
				target.set_physics_process(false)
			for c in target.get_children():
				var info := "%s %s script %s (%d nodes)" % [c.name, c.get_class(), (c.get_script().resource_path if c.get_script() else "-"), c.find_children("*", "", true, false).size()]
				var e0 := lg.n
				print("BISECT freeing ", info)
				c.queue_free()
				await A.frames(3)
				if lg.n > e0:
					hits.append("%d errors queue_freeing %s" % [lg.n - e0, info])
		var e1 := lg.n
		main.queue_free()
		await A.frames(3)
		print("BISECT freeing the rest of main: %d errors" % (lg.n - e1))
		for nm in ["FX", "Sfx", "Game", "Dev"]:                  # then what lives in the autoloads (freed only at quit)
			var au := h.get_tree().root.get_node_or_null(nm)
			if au == null:
				continue
			for c in au.get_children():
				var e2 := lg.n
				var ci := "%s/%s %s script %s (%d nodes)" % [nm, c.name, c.get_class(), (c.get_script().resource_path if c.get_script() else "-"), c.find_children("*", "", true, false).size()]
				c.queue_free()
				await A.frames(3)
				if lg.n > e2:
					hits.append("%d errors queue_freeing %s" % [lg.n - e2, ci])
		for line in hits:
			print("BISECT HIT ", line)
		Game.state = &"menu"
		return
	_free_post(main)
	print("BISECT after main: %d errors" % lg.n)
	for nm in ["FX", "Sfx", "Game", "Dev"]:
		var au := h.get_tree().root.get_node_or_null(nm)
		if au != null:
			for c in au.get_children():
				_free_post(c)
	print("BISECT after autoload children: %d errors" % lg.n)
	for line in hits:
		print("BISECT HIT ", line)
	Game.state = &"menu"
