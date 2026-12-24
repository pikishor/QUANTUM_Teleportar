extends RefCounted
## w148 integration (score_w147.md, a regression of wave 147: the very tall alien's neck "stretched into a thin bare post with the head on top"; "a small-build sitter sits sunk into the
## terrace chair"). The three crowd meshes and the animation texture the GPU gets, shaped here the way prop_crowd_core.gdshaderinc shapes them (its own constants are read from the file; without
## them, the wave 147 formula).
##  N1 neck   on no mesh is an edge of a neck or a head drawn out more than 2.6 times its height in the model, or by more than 0.2 m                                [3cd62578 fails]
##  N2 tall   the sylph is still over 2.2 m
##  S1 seats  in the seated clips every build's pelvis is within 4 cm of the standard sitter's (the chair), and no sole goes under the floor                          [3cd62578 fails]
## Run: tools/test.sh tests/test_w148_people_shape.gd
const Crowd := preload("res://scripts/ambient/ambient_crowd.gd")
const SYLPH := 6

var inc := ""
var heads: Array[Vector4] = []
var build: Array[Vector3] = []
var img: Image
var clips: Dictionary


func run(_host: Node) -> void:
	inc = FileAccess.get_file_as_string("res://assets/shaders/prop_crowd_core.gdshaderinc")
	for m in _table("const vec4 HEADS[13]", "vec4\\(([0-9.]+), ([0-9.]+), ([0-9.]+), ([0-9.]+)\\)"):
		heads.append(Vector4(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3)), float(m.get_string(4))))
	for m in _table("const vec3 BUILD[13]", "vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\)"):
		build.append(Vector3(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3))))
	TestLib.check(heads.size() == 13 and build.size() == 13, "the shader's head and build tables are read")
	var f: Dictionary = Crowd.skin_files()
	img = (f["anim"] as Texture2D).get_image()
	clips = Crowd.clip_table()
	var top := 0.0
	for lod: String in ["hi", "near", "far"]:
		var arr := (f[lod] as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var c0: PackedByteArray = arr[Mesh.ARRAY_CUSTOM0]
		var c1: PackedByteArray = arr[Mesh.ARRAY_CUSTOM1]
		var shaped := PackedVector3Array()
		var headish := PackedByteArray()
		for i in v.size():
			var piece := int(floor(c0[i * 4 + 1] / 255.0 * 20.0 + 0.5))
			shaped.append(_shape(v[i], c1[i * 4], c1[i * 4 + 1], piece, SYLPH))
			headish.append(1 if piece == 0 and (c1[i * 4] == 4 or c1[i * 4] == 5) else 0)
			if piece == 0:
				top = maxf(top, shaped[i].y)
		var worst := 0.0
		var longest := 0.0
		for t in range(0, idx.size(), 3):
			for e in 3:
				var a := idx[t + e]
				var b := idx[t + (e + 1) % 3]
				if headish[a] == 0 or headish[b] == 0:
					continue
				var was := absf(v[a].y - v[b].y) * build[SYLPH].y
				var now := absf(shaped[a].y - shaped[b].y)
				if was > 0.012:
					worst = maxf(worst, now / was)
				longest = maxf(longest, now - was)
		TestLib.check(worst > 0.5 and worst <= 2.6 and longest <= 0.2, "N1 %s: the sylph's neck and head, the most drawn-out edge is %.1f times its height, +%.2f m (limits 2.6, 0.2)" % [lod, worst, longest])
	TestLib.check(top > 2.2, "N2 the sylph stands %.2f m" % top)

	# seats: the pelvis and the soles in the seated clips, per archetype
	var hi := (f["hi"] as ArrayMesh).surface_get_arrays(0)
	var hv: PackedVector3Array = hi[Mesh.ARRAY_VERTEX]
	var h0: PackedByteArray = hi[Mesh.ARRAY_CUSTOM0]
	var h1: PackedByteArray = hi[Mesh.ARRAY_CUSTOM1]
	var hips: Array[int] = []
	var soles: Array[int] = []
	for i in hv.size():
		if h0[i * 4 + 1] >= 6 or h0[i * 4 + 3] >= 128:
			continue
		if h1[i * 4] == 0 and h1[i * 4 + 2] > 240:
			hips.append(i)
		elif hv[i].y < 0.012:
			soles.append(i)
	TestLib.check(hips.size() > 4 and soles.size() > 8, "pelvis (%d) and sole (%d) vertices of the detailed mesh" % [hips.size(), soles.size()])
	for clip: StringName in [&"sit", &"sit_talk", &"sit_drink", &"sit_phone"]:
		var seat := []
		var floor_y := []
		for a in 13:
			var hip := 0.0
			for i in hips:
				hip += _seated(_skin(_shape(hv[i], h1[i * 4], h1[i * 4 + 1], 0, a), h1[i * 4], h1[i * 4 + 1], h1[i * 4 + 2] / 255.0, clip), a).y
			seat.append(hip / hips.size())
			var low := INF
			for i in soles:
				low = minf(low, _seated(_skin(_shape(hv[i], h1[i * 4], h1[i * 4 + 1], 0, a), h1[i * 4], h1[i * 4 + 1], h1[i * 4 + 2] / 255.0, clip), a).y)
			floor_y.append(low)
		var worst := 0.0
		var who := 0
		var under := 0.0
		for a in 13:
			if absf(float(seat[a]) - float(seat[0])) > worst:
				worst = absf(float(seat[a]) - float(seat[0]))
				who = a
			under = minf(under, float(floor_y[a]))
		TestLib.check(worst <= 0.04 and under > -0.04, "S1 %s: pelvis %.2f m for the standard build, the furthest off is archetype %d by %.2f m (limit 0.04); lowest sole %.3f m" % [clip, seat[0], who, worst, under])


func _table(head: String, rx: String) -> Array[RegExMatch]:
	var at := inc.find(head)
	return RegEx.create_from_string(rx).search_all(inc.substr(at, inc.find(";", at) - at))


func _const(name: String, fallback: float) -> float:
	var m := RegEx.create_from_string("const float %s = ([0-9.]+)" % name).search(inc)
	return float(m.get_string(1)) if m != null else fallback


func _ramp() -> Vector2:
	var m := RegEx.create_from_string("const vec2 NECK_RAMP = vec2\\(([0-9.]+), ([0-9.]+)\\)").search(inc)
	return Vector2(float(m.get_string(1)), float(m.get_string(2))) if m != null else Vector2(1.50, 1.58)


## The bind-pose build of one vertex (head and neck), as in the shader.
func _shape(p: Vector3, ba: int, bb: int, piece: int, a: int) -> Vector3:
	var h := heads[a]
	var on_head := ba == 5 or (ba == 4 and bb == 5)
	var neck_max := _const("NECK_MAX", 9.0)
	var neck := minf(h.w, neck_max)
	var v := p
	var hw := smoothstep(1.50, 1.58, v.y) if on_head else 0.0
	if piece in [1, 4, 6, 8, 9, 13] or (piece >= 15 and piece != 17):
		hw = 1.0
	if h.w > neck_max and (on_head or ba == 4) and piece == 0:
		var small := smoothstep(1.56, 1.62, v.y)
		v.x *= lerpf(1.0, h.x, small)
		v.z *= lerpf(1.0, h.z, small)
		v.y = lerpf(v.y, 1.58 + (v.y - 1.58) * h.y, small) + neck * smoothstep(_ramp().x, _ramp().y, p.y)
	else:
		v.x *= lerpf(1.0, h.x, hw)
		v.z *= lerpf(1.0, h.z, hw)
		v.y = lerpf(v.y, 1.58 + (v.y - 1.58) * h.y + neck, hw)
	if ba != 4 and ba != 5:
		return v
	return v * Vector3(build[a].x, build[a].y * _tall(a), build[a].z)          # head and neck are measured built; the others are built after skinning


func _tall(a: int) -> float:
	return 1.0 + (heads[a].w - minf(heads[a].w, _const("NECK_MAX", 9.0))) / 1.75


## After the skinning: the build, and on a chair the lift to the seat.
func _seated(p: Vector3, a: int) -> Vector3:
	var v := p * Vector3(build[a].x, build[a].y * _tall(a), build[a].z)
	var sit := _const("SIT_PELVIS", -1.0)
	if sit > 0.0 and inc.contains("if (flags > 3.5) {"):
		var hip := sit * build[a].y * _tall(a)
		var lift := sit - hip
		v.y += lerpf(maxf(lift - _const("SIT_HANG", 0.0), 0.0), lift, smoothstep(0.03, hip, v.y))
	return v


func _skin(p: Vector3, ba: int, bb: int, wa: float, clip: StringName) -> Vector3:
	var e: Dictionary = clips[String(clip)]
	var row := float(e["row"]) + 0.3 * float(e["n"])
	var y0 := clampi(int(floor(row)), 0, img.get_height() - 1)
	var y1 := mini(y0 + 1, img.get_height() - 1)
	var u: float = row - floor(row)
	var out := Vector3.ZERO
	for b in ([[ba, wa], [bb, 1.0 - wa]] if wa <= 0.995 else [[ba, 1.0]]):
		var q := Vector3.ZERO
		for r in 3:
			var x := int(b[0]) * 3 + r
			var m := img.get_pixel(x, y0).lerp(img.get_pixel(x, y1), u)
			q[r] = m.r * p.x + m.g * p.y + m.b * p.z + m.a
		out += q * float(b[1])
	return out
