extends "res://tests/assets_showcase.gd"
## w147-models-anim look-dev and film strip of the street crowd's people with the real crowd shader. Saves W147_OUT/<view>.png and quits. Views (W147_VIEWS=a,b for some):
##   row0 / row1      the 13 archetypes (detailed mesh, standing)         lods      hi / near / far side by side         face     two heads close up
##   sit              the seated clips from the side                      stand     the standing clips
##   strip_walk / strip_stroll / strip_run      eight phases of one gait cycle, side view, each person drawn where the phase puts him (a film strip: the planted foot stays on its mark)
##   W147_OLD=1: the old citizen (row0, row1, strip_walk)
## Run: W147_OUT=/tmp/x tools/w147_people.sh
const Crowd := preload("res://scripts/ambient/ambient_crowd.gd")
const Line := preload("res://tests/citizen_lineup.gd")
const VIEWS := ["row0", "row1", "lods", "face", "sit", "stand", "strip_walk", "strip_stroll", "strip_run"]
var _cam: Camera3D
var _nodes: Array = []
var _old := false


func _ready() -> void:
	studio = true
	_build_environment()
	_build_ground()
	_build_lights()
	_old = OS.get_environment("W147_OLD") == "1"
	_cam = Camera3D.new()
	_cam.fov = 30.0
	add_child(_cam)
	_cam.make_current()
	_go.call_deferred()


func _person(mesh: Mesh, pos: Vector3, yaw: float, seed: float, clip: int, ph := 0.0, custom := Color(0, 0, 0, 0), size := 1.0) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), pos))
	mm.set_instance_color(0, Color.WHITE if _old else Color(clip, clip, 1.0, ph))
	custom.r = seed
	mm.set_instance_custom_data(0, custom)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/prop_crowd.gdshader") if _old else load(Crowd.SKIN_SHADER)
	if not _old:
		Crowd.skin_params(mat)
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 6, 80))
	add_child(mi)
	_nodes.append(mi)


func _look(from: Vector3, at: Vector3, fov := 30.0) -> void:
	_cam.fov = fov
	_cam.position = from
	_cam.look_at(at, Vector3.UP)


func _go() -> void:
	var m := {}
	if _old:
		var a := Crowd._person_meshes()
		m = {"hi": a[0], "near": a[0], "far": a[1]}
	else:
		m = Crowd.skin_files()
	var want := OS.get_environment("W147_VIEWS")
	for v: String in VIEWS:
		if want != "" and not want.split(",").has(v):
			continue
		if _old and v not in ["row0", "row1", "strip_walk"]:
			continue
		for n in _nodes:
			n.queue_free()
		_nodes.clear()
		match v:
			"row0", "row1":
				var n0 := 0 if v == "row0" else 7
				for k in 7:
					var a := n0 + k
					if a > 12:
						break
					var cu := Color(0, 0.9 * k, 0.0, 1.0 if a == 2 else 0.0)
					_person(m["hi"], Vector3(3.6 - 1.2 * k, 0, 0), 0.35, Line.arch_seed(a, 0.2 + 0.25 * (k % 3)), (Crowd.C_IDLE_UMB if a == 2 else (Crowd.C_TRAY if a == 9 else Crowd.C_IDLE)), 0.0, cu)
				_look(Vector3(0, 1.5, -10), Vector3(0, 1.05, 0), 25.0)
			"lods":
				for k in 6:
					_person(m[["hi", "near", "far"][k % 3]], Vector3(2.8 - 1.1 * k, 0, 0), 0.4, Line.arch_seed(0 if k < 3 else 4, 0.6), Crowd.C_WALK, 0.1)
				_look(Vector3(0, 1.4, -8), Vector3(0, 1.0, 0), 25.0)
			"face":
				for k in 4:
					_person(m["hi"], Vector3(0.75 - 0.5 * k, 0, 0), 0.25, Line.arch_seed([0, 0, 3, 7][k], [0.1, 0.9, 0.2, 0.4][k]), Crowd.C_IDLE)
				_look(Vector3(0, 1.65, -3.2), Vector3(0, 1.5, 0), 25.0)
			"sit":
				for k in 6:
					_person(m["hi"], Vector3(3.6 - 1.45 * k, 0, 0), 0.9 if k < 4 else -0.7, Line.arch_seed([0, 7, 0, 5, 3, 1][k], 0.33 * (k % 3)), [Crowd.C_SIT, Crowd.C_SIT_TALK, Crowd.C_SIT_DRINK, Crowd.C_SIT_PHONE, Crowd.C_SIT_TALK, Crowd.C_SIT_DRINK][k], 0.0, Color(0, 0, 0, 4.0))
					var b := MeshInstance3D.new()
					b.mesh = BoxMesh.new()
					(b.mesh as BoxMesh).size = Vector3(0.42, 0.46, 0.42)
					b.position = Vector3(3.6 - 1.45 * k, 0.23, 0)
					add_child(b)
					_nodes.append(b)
				_look(Vector3(0, 1.4, -9), Vector3(0, 0.8, 0), 27.0)
			"stand":
				for k in 7:
					_person(m["hi"], Vector3(3.6 - 1.2 * k, 0, 0), 0.4, Line.arch_seed([0, 1, 7, 0, 12, 9, 2][k], 0.3 * (k % 4)), [Crowd.C_TALK, Crowd.C_NOD, Crowd.C_PHONE, Crowd.C_FOLD, Crowd.C_COWER, Crowd.C_WALK_TRAY, Crowd.C_WALK_UMB][k], 0.3, Color(0, 0, 0, 1.0 if k == 6 else 0.0))
				_look(Vector3(0, 1.5, -10), Vector3(0, 1.05, 0), 25.0)
			_:
				var clip: int = {"strip_walk": Crowd.C_WALK, "strip_stroll": Crowd.C_STROLL, "strip_run": Crowd.C_RUN}[v]
				var st := 1.38 if _old else float((Crowd.clip_table()[String(Crowd.CLIPS[clip])] as Dictionary)["stride"])
				for row in 1:
					for k in 9:
						# eight phases of a cycle: the body moves by the stride / 8 each time; the figures are spread by a fixed extra step so they do not overlap
						var x := -4.0 + 1.0 * k
						_person(m["hi"], Vector3(x, 0, 0), -PI * 0.5, Line.arch_seed(0, 0.3), clip, float(k) / 8.0, Color(0, TAU * (st * k / 8.0) * 2.7 / TAU, 0.9 if v != "strip_run" else 2.17, 0.0))
				_look(Vector3(0, 1.2, -11), Vector3(0, 0.9, 0), 25.0)
		for f in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var p := OS.get_environment("W147_OUT").path_join(("old_" if _old else "") + v + ".png")
		get_viewport().get_texture().get_image().save_png(p)
		print("W147SHOT ", p)
	get_tree().quit()
