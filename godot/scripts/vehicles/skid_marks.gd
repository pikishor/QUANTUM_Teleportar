class_name SkidMarks
extends MeshInstance3D
## w148-look: the black lines tyres leave on the road (hard braking, wheelspin, a drift). Before, the tyres squealed and smoked and the street stayed clean.
## One mesh for every car in play: a ring of MAX_SEG quads made once, a new piece writes its 4 corners into the vertex buffer (no rebuild, no allocation per frame), one draw call while there
## are marks near the camera and none otherwise. They wear off after LIFE seconds (the shader compares the birth time in uv2 with `now`).
## W148_OLD=1: none.
const MAX_SEG := 320
const STEP := 0.38                       ## m between two corners of a line
const LIFE := 16.0
const LIFT := 0.022
const SKID_MIN := 0.32                   ## Vehicle.skid from which rubber stays on the road
static var on := OS.get_environment("W148_OLD") != "1"
static var _me: SkidMarks

var laid := 0                            ## pieces laid since the start (tests)
var _next := 0
var _lines := {}                         ## vehicle instance id -> 4 x {l, r (the last corner pair), p, on}
var _now := 0.0
var _last_mark := -100.0
var _mat: ShaderMaterial
var _verts := PackedVector3Array()


static func of(world: Node) -> SkidMarks:
	if _me == null or not is_instance_valid(_me) or not _me.is_inside_tree():
		_me = SkidMarks.new()
		_me.name = "SkidMarks"
		world.add_child(_me)
	return _me


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_verts.resize(MAX_SEG * 4)
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	uv.resize(MAX_SEG * 4)
	uv2.resize(MAX_SEG * 4)
	for i in MAX_SEG:
		var b := i * 4
		idx.append_array([b, b + 1, b + 2, b + 2, b + 1, b + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _verts
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/skid_marks.gdshader")
	_mat.set_shader_parameter(&"life", LIFE)
	_mat.render_priority = -20
	am.surface_set_material(0, _mat)
	mesh = am
	visible = false


func _process(dt: float) -> void:
	if not visible:
		return
	_now += dt
	_mat.set_shader_parameter(&"now", _now)
	if _now - _last_mark > LIFE:
		visible = false
		_lines.clear()


## One tick of a car on the road: `wheels` = the ground points of its tyres (world), `strength` 0..1 each (0 = this tyre rolls), `side` = the axle direction, `width` = the tread.
func track(id: int, wheels: PackedVector3Array, strength: PackedFloat32Array, side: Vector3, width: float) -> void:
	if not _lines.has(id):
		var any := false
		for s in strength:
			any = any or s > 0.0
		if not any:
			return
		_lines[id] = [null, null, null, null]
	var ln: Array = _lines[id]
	for k in mini(wheels.size(), 4):
		var s := strength[k]
		if s <= 0.0:
			ln[k] = null
			continue
		var p := wheels[k] + Vector3(0.0, LIFT, 0.0)
		if ln[k] == null or (ln[k]["p"] as Vector3).distance_to(p) > 4.0:
			ln[k] = {"p": p, "l": p - side * width * 0.5, "r": p + side * width * 0.5, "s": 0.0}
			continue
		var o: Dictionary = ln[k]
		var d := p - (o["p"] as Vector3)
		if d.length() < STEP:
			continue
		var across := d.cross(Vector3.UP).normalized()                       # square to the way it slides; a tyre that slides sideways leaves a wide line
		var w := lerpf(width * 1.5, width, absf(across.dot(side)))
		var l := p - across * w * 0.5
		var r := p + across * w * 0.5
		_put(o["l"], o["r"], l, r, float(o["s"]), s)
		o["p"] = p
		o["l"] = l
		o["r"] = r
		o["s"] = s


func _put(l0: Vector3, r0: Vector3, l1: Vector3, r1: Vector3, s0: float, s1: float) -> void:
	if not visible:
		visible = true
	_last_mark = _now
	var am := mesh as ArrayMesh
	var v := PackedVector3Array([l0, r0, l1, r1])
	am.surface_update_vertex_region(0, _next * 4 * 12, v.to_byte_array())
	var a := PackedFloat32Array([0.0, s0, _now, 1.0, 1.0, s0, _now, 1.0, 0.0, s1, _now, 1.0, 1.0, s1, _now, 1.0])
	am.surface_update_attribute_region(0, _next * 4 * 16, a.to_byte_array())
	for i in 4:
		_verts[_next * 4 + i] = v[i]
	_next = (_next + 1) % MAX_SEG
	laid += 1
	if laid % 6 == 1:                                                        # the box the renderer culls with
		var ab := AABB(l0, Vector3.ZERO)
		for q in _verts:
			if q != Vector3.ZERO and q.distance_squared_to(l0) < 40000.0:
				ab = ab.expand(q)
		custom_aabb = ab.grow(4.0)
