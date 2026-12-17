extends RefCounted
## w144-polish DEV PROBE: which engine node logs "Parameter material is null" when it is freed (Label3D, Sprite3D, TextMesh ...), counted by OS.add_logger.

class ErrLog extends Logger:
	var n := 0
	func _log_error(function: String, _f: String, _l: int, code: String, rationale: String, _e: bool, _t: int, _bt: Array[ScriptBacktrace]) -> void:
		if function.begins_with("material_") or code.contains("\"material\"") or rationale.contains("\"material\""):
			n += 1
	func _log_message(_m: String, _e: bool) -> void:
		pass


func run(h: Node) -> void:
	var lg := ErrLog.new()
	OS.add_logger(lg)
	var cam := Camera3D.new()
	h.add_child(cam)
	for kind in ["Label3D", "Label3D_outline", "Label3D_hidden", "Sprite3D", "MeshInstance3D_text", "CPUParticles3D"]:
		var n: Node3D
		match kind:
			"Label3D", "Label3D_outline", "Label3D_hidden":
				var l := Label3D.new()
				l.text = "123"
				l.outline_size = 6 if kind != "Label3D" else 0
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.visible = kind != "Label3D_hidden"
				n = l
			"Sprite3D":
				var s := Sprite3D.new()
				var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
				s.texture = ImageTexture.create_from_image(img)
				n = s
			"MeshInstance3D_text":
				var m := MeshInstance3D.new()
				var tm := TextMesh.new()
				tm.text = "AB"
				m.mesh = tm
				n = m
			"CPUParticles3D":
				n = CPUParticles3D.new()
		n.position = Vector3(0, 0, -4)
		h.add_child(n)
		for i in 5:
			await h.get_tree().process_frame
		if n is Label3D:
			(n as Label3D).text = "4567"
			await h.get_tree().process_frame
		var e0 := lg.n
		n.free()
		await h.get_tree().process_frame
		await h.get_tree().process_frame
		print("LBL %s: material errors when freed %d" % [kind, lg.n - e0])
	TestLib.check(true, "probe ran")
