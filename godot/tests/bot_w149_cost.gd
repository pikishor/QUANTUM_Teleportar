extends "res://tests/bot_perf.gd"
## w149-speed probe (not a test): what every geometry family of the staged perf view REALLY costs in the frame, shadow passes, LOD and culling included. The staged view of
## tests/bot_perf.gd; then each family ("parent/name", digits stripped, the city's own included) is hidden for one frame and the frame's total draws and triangles
## are read (PerfProbe.snapshot): the difference to the full frame is its cost. Prints the families by triangles and by draws.
##   QUALITY=1 tools/bot.sh res://tests/bot_w149_cost.gd /tmp/x 100000 1        (W149_MIN_TRIS=n: only families whose meshes hold at least n triangles, default 0)
var _fam := {}                        ## key -> Array[GeometryInstance3D]
var _keys: Array = []
var _k := -1
var _kf := 0
var _base := {}
var _rows: Array = []
var _hidden := ""
var _since := 0


func step(t: float, d: float) -> bool:
	if _frame < SETTLE + 8:
		super.step(t, d)
		return false
	_frame += 1
	if _k < 0:
		_collect()
		_k = 0
		_kf = 0
		return false
	_kf += 1
	if _keys.is_empty():
		return true
	if _k == 0:                                                       # the full frame first (the maximum of 4 frames)
		if _kf >= 3:
			_max_into(_base, PerfProbe.snapshot(_p.get_viewport()))
		if _kf >= 6:
			print("W149COST full frame: total draws %d, triangles %d (%d families)" % [_base["total_draws"], _base["total_prims"], _keys.size()])
			_k = 1
			_kf = 0
		return false
	# One frame per family: at each step the frame just drawn had family k - 1 hidden; it is read, shown again, and the next one is hidden. Every 12 families a full
	# frame is drawn and read again (the street moves on: a family is compared with the full frame nearest to it).
	var s := PerfProbe.snapshot(_p.get_viewport())
	if _hidden != "":
		_rows.append([int(_base["total_prims"]) - int(s["total_prims"]), int(_base["total_draws"]) - int(s["total_draws"]), _hidden, (_fam[_hidden] as Array).size()])
		_show(_hidden, true)
		_hidden = ""
		_since += 1
		if _since >= 12 and _k <= _keys.size():
			_since = 0
			return false                                              # the next frame is a full one
	else:
		_base = s
	if _k > _keys.size():
		pass
	else:
		_hidden = _keys[_k - 1]
		_show(_hidden, false)
		_k += 1
		return false
	_rows.sort_custom(func(a, b): return a[0] > b[0])
	print("W149COST by triangles (triangles, draws, family, nodes):")
	for r: Array in _rows:
		if int(r[0]) >= 300 or int(r[1]) != 0:
			print("  %7d  %3d  %s  x%d" % [r[0], r[1], r[2], r[3]])
	_p.get_tree().quit()
	return true


func _collect() -> void:
	var min_t := int(OS.get_environment("W149_MIN_TRIS")) if OS.get_environment("W149_MIN_TRIS") != "" else 0
	var tris := {}
	var stack: Array = [_p.get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
			var key := "%s/%s" % [str(n.get_parent().name).rstrip("0123456789"), str(n.name).rstrip("0123456789")]
			if not _fam.has(key):
				_fam[key] = []
			(_fam[key] as Array).append(n)
			var tt := 0
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				tt = PerfProbe.mesh_triangles((n as MeshInstance3D).mesh)
			elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null and (n as MultiMeshInstance3D).multimesh.mesh != null:
				var mm := (n as MultiMeshInstance3D).multimesh
				tt = PerfProbe.mesh_triangles(mm.mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
			tris[key] = int(tris.get(key, 0)) + tt
	for k in _fam:
		if int(tris[k]) >= min_t:
			_keys.append(k)
	if OS.get_environment("W149_CANVAS") != "":                       # the HUD too: every visible canvas item two levels under a CanvasLayer
		_keys.clear()
		for layer in _p.get_tree().root.find_children("*", "CanvasLayer", true, false):
			if not (layer as CanvasLayer).visible:
				continue
			for c in layer.get_children():
				if c is CanvasItem and (c as CanvasItem).visible:
					var subs: Array = [c]
					if OS.get_environment("W149_CANVAS") == "2":
						subs = []
						for g in c.get_children():
							if g is CanvasItem and (g as CanvasItem).visible:
								subs.append(g)
					for g in subs:
						var key := "canvas %s/%s%s" % [layer.name, c.name, ("/" + str(g.name)) if g != c else ""]
						_fam[key] = [g]
						_keys.append(key)


func _show(key: String, on: bool) -> void:
	for n in _fam[key]:
		if is_instance_valid(n):
			n.set(&"visible", on)
