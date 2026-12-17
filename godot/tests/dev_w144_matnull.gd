extends RefCounted
## w144-polish DEV PROBE (not a suite test): traces the engine error "Parameter material is null" (score_w143: 44 a probe run). It runs another test (D_TEST, default the
## wave 143 blast proof) and, every frame, records which GeometryInstance3D nodes appeared or changed their materials. An engine error (OS.add_logger) prints the nodes
## that changed in the frame before it, with their material classes and RID validity.
##   tools/test.sh-like: godot --headless --path . res://tests/runner.tscn -- --test=res://tests/dev_w144_matnull.gd --timeout=600

const TIMEOUT_SECONDS := 600


class ErrLog extends Logger:
	var hits := 0
	func _log_error(function: String, _file: String, _line: int, _code: String, rationale: String, _editor_notify: bool, _error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		if rationale.contains("material") or function.begins_with("material_"):
			hits += 1


var _sig := {}
var _changed: Array[String] = []
var _prev_changed: Array[String] = []
var _lg: ErrLog
var _seen_hits := 0
var _tree: SceneTree


func _mat_sig(m: Material) -> String:
	if m == null:
		return "-"
	return "%s#%d(rid %d)%s" % [m.get_class(), m.get_instance_id(), m.get_rid().get_id(), ("+" + _mat_sig(m.next_pass)) if m.next_pass != null else ""]


func _node_sig(g: GeometryInstance3D) -> String:
	var parts: Array[String] = [_mat_sig(g.material_override), _mat_sig(g.material_overlay)]
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh != null:
			parts.append("mesh %s#%d" % [mi.mesh.get_class(), mi.mesh.get_instance_id()])
			for i in mi.mesh.get_surface_count():
				parts.append("s%d %s / %s" % [i, _mat_sig(mi.mesh.surface_get_material(i)), _mat_sig(mi.get_surface_override_material(i))])
	elif g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			for i in mm.mesh.get_surface_count():
				parts.append("mm s%d %s" % [i, _mat_sig(mm.mesh.surface_get_material(i))])
	elif g is GPUParticles3D:
		var gp := g as GPUParticles3D
		parts.append("pm " + _mat_sig(gp.process_material))
		if gp.draw_pass_1 != null:
			for i in gp.draw_pass_1.get_surface_count():
				parts.append("dp s%d %s" % [i, _mat_sig(gp.draw_pass_1.surface_get_material(i))])
	return " | ".join(parts)


func _frame() -> void:
	if _lg.hits > _seen_hits:
		print("MATNULL %d new error(s) after a frame where these changed (%d):" % [_lg.hits - _seen_hits, _changed.size()])
		for c in _changed:
			print("   ", c)
		print("   (the frame before: %d)" % _prev_changed.size())
		for c in _prev_changed.slice(0, 40):
			print("   prev ", c)
		_seen_hits = _lg.hits
	_prev_changed = _changed
	_changed = []
	var now := {}
	for n in _tree.root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var s := _node_sig(g)
		var id := g.get_instance_id()
		now[id] = s
		if _sig.get(id, "") != s:
			_changed.append("%s %s (%s) vis %s: %s" % ["NEW" if not _sig.has(id) else "CHG", g.get_path(), g.get_class(), g.is_visible_in_tree(), s])
	_sig = now


func run(h: Node) -> void:
	_tree = h.get_tree()
	_lg = ErrLog.new()
	OS.add_logger(_lg)
	_tree.process_frame.connect(_frame)
	var path := OS.get_environment("D_TEST") if OS.get_environment("D_TEST") != "" else "res://tests/test_w143_blast_proof.gd"
	var t = (load(path) as GDScript).new()
	await t.run(h)
	await _tree.process_frame
	await _tree.process_frame
	_tree.process_frame.disconnect(_frame)
	print("MATNULL total errors %d" % _lg.hits)
	var ids := Node.get_orphan_node_ids()
	print("MATNULL orphans at the end: %d" % ids.size())
	for id in ids.slice(0, 30):
		var o := instance_from_id(id) as Node
		if o != null:
			print("   orphan %s %s parent-less, kids %d" % [o.get_class(), o.name, o.get_child_count()])
