extends RefCounted
## WAVE 145 "Parameter material is null" (score_w144: "the builder reports 4 material errors when em:hound is freed"; scripts/common/mat_keep.gd says what it is).
## An OS logger counts the renderer's material errors (the headless Dummy renderer logs them too, one line each).
##   N1 a mesh node with its own override material, added to the tree and freed before the renderer looked at it: no material error (a guard: the checker found it passes
##      on the old code too under the headless Dummy renderer, so it proves nothing about the fix on its own)
##   N2 the same with a surface override material and with an overlay material (a guard, as N1)
##   N3 a material that something else still holds is not the keeper's business: it is alive after the free, and the keeper lets go of its own after HOLD_FRAMES frames
##   N4 [old fails] the real main scene: boot, the three quality levels, an em:hound boss spawned and cleared in one frame, the scene freed: no material error
## W145_OLD=1 switches the keeper off (MatKeep.enabled = false): N4 fails (checker, w145: 1 "Parameter material is null" at "scene freed", material_get_instance_shader_parameters).
## Run: tools/test.sh tests/test_w145_matnull.gd
const TIMEOUT_SECONDS := 140


class ErrLog extends Logger:
	var n := 0
	var step := ""
	var rows: Array[String] = []
	func _log_error(function: String, _fi: String, _l: int, code: String, rationale: String, _e: bool, _t: int, _bt: Array[ScriptBacktrace]) -> void:
		if function.begins_with("material_") or code.contains("\"material\"") or rationale.contains("\"material\""):
			n += 1
			rows.append("[%s] %s" % [step, function])
	func _log_message(_m: String, _e: bool) -> void:
		pass


func _f(h: Node, n: int) -> void:
	for i in n:
		await h.get_tree().physics_frame
		await h.get_tree().process_frame


func _mesh_node(kind: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0, 1)
	match kind:
		0: mi.material_override = m
		1: mi.set_surface_override_material(0, m)
		2: mi.material_overlay = m
	return mi


func run(h: Node) -> void:
	if OS.get_environment("W145_OLD") == "1":
		MatKeep.enabled = false
	var lg := ErrLog.new()
	OS.add_logger(lg)
	var names := ["an override material", "a surface override material", "an overlay material"]
	for kind in 3:
		lg.step = names[kind]
		var e0 := lg.n
		for k in 4:
			var mi := _mesh_node(kind)
			h.add_child(mi)
			mi.free()
		TestLib.check(lg.n == e0, "%s a mesh node with %s of its own, made and freed in one frame: no material error (%d)" % ["N1" if kind == 0 else "N2", names[kind], lg.n - e0])
		await _f(h, 1)
	# N3: a shared material is not kept alive by anything but its holders; the keeper lets go
	var shared := StandardMaterial3D.new()
	var mi2 := MeshInstance3D.new()
	mi2.mesh = BoxMesh.new()
	mi2.material_override = shared
	h.add_child(mi2)
	var own: WeakRef = weakref(mi2.material_override)
	var k0 := MatKeep.kept
	mi2.free()
	TestLib.check(own.get_ref() == shared and (MatKeep.kept == k0 + 1 or not MatKeep.enabled), "N3 the keeper took the freed node's material in (%d)" % (MatKeep.kept - k0))
	shared = null
	await _f(h, MatKeep.HOLD_FRAMES + 2)
	TestLib.check(own.get_ref() == null, "N3 and let go of it %d frames later (nothing else holds it: freed)" % MatKeep.HOLD_FRAMES)
	# N4: the real scene
	var e1 := lg.n
	Sfx.muted = true
	Game.force_touch = true
	lg.step = "boot"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await _f(h, 20)
	Game.state = &"play"
	for q: int in [0, 1, 2, 0]:
		lg.step = "quality %d" % q
		Game.set_quality(q)
		await _f(h, 6)
	var em := Game.enemies as EnemyManager
	var p := Game.player as Player
	TestMode.god = true
	lg.step = "the patrols cleared"
	em.patrol_groups().clear()
	em.clear()
	await _f(h, 3)
	lg.step = "hound, cleared in the frame it was made"
	var hound := em.spawn(&"hound", p.global_position + Vector3(20.0, 0.0, 0.0), true, false)
	TestLib.check(hound != null, "N4 an em:hound spawns")
	em.clear()
	await _f(h, 3)
	lg.step = "hound, fought for a second, then cleared"
	em.spawn(&"hound", p.global_position + Vector3(20.0, 0.0, 0.0), true, false)
	await _f(h, 60)
	em.clear()
	await _f(h, 3)
	lg.step = "scene freed"
	Game.state = &"menu"
	Game.force_touch = false
	main.queue_free()
	await _f(h, 4)
	OS.remove_logger(lg)
	TestLib.check(lg.n == e1, "N4 [old fails] boot, the three quality levels, an em:hound made and cleared, the scene freed: no material error (%d: %s)" % [lg.n - e1, str(lg.rows)])
	MatKeep.enabled = true
