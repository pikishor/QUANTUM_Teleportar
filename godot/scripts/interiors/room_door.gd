class_name RoomDoor
extends Node3D
## w150-rooms: a door that opens. The node stands at the hinge; the leaf runs along its local +x. It swings away from the hero when he comes near and shuts behind him.
## No collider: the doorway is the wall's own gap, so nobody can get stuck on a leaf.

const NEAR := 1.9
const SPEED := 4.5           ## radians per second
const OPEN := 2.5           ## (back against the wall: a leaf standing in the room hid the hero from the camera)

static var _mat: StandardMaterial3D
static var _meshes := {}

var width := 1.2
var swing := 0.0
var _t := 0.0


static func make(p_width: float, p_height: float, col := Color(0.34, 0.22, 0.13)) -> RoomDoor:
	var d := RoomDoor.new()
	d.name = "RoomDoor"
	d.width = p_width
	d.add_to_group(&"room_doors")
	var mi := MeshInstance3D.new()
	mi.mesh = _leaf(p_width, p_height, col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(mi)
	return d


## A panelled leaf: the slab, two raised panels on each face and a handle on each face.
static func _leaf(w: float, h: float, col: Color) -> ArrayMesh:
	var key := "%.2f:%.2f:%s" % [w, h, col.to_html()]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(st, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w - 0.04, h - 0.03, 0.05), col)
	for side in [-1.0, 1.0]:
		_part(st, Vector3(w * 0.5, h * 0.72, side * 0.032), Vector3(w * 0.66, h * 0.36, 0.014), col * 1.22)
		_part(st, Vector3(w * 0.5, h * 0.27, side * 0.032), Vector3(w * 0.66, h * 0.34, 0.014), col * 1.22)
		_part(st, Vector3(w - 0.14, h * 0.47, side * 0.055), Vector3(0.14, 0.035, 0.04), Color(0.75, 0.62, 0.3))
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.disable_fog = true
	var m := st.commit()
	m.surface_set_material(0, _mat)
	_meshes[key] = m
	return m


static func _part(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var box := BoxMesh.new()
	box.size = s
	var a := box.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i: int in a[Mesh.ARRAY_INDEX]:
		var shade := 0.6 + 0.2 * n[i].y + 0.14 * absf(n[i].z) + 0.05 * n[i].x
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
		st.add_vertex(v[i] + c)


func _physics_process(delta: float) -> void:
	var p := Game.player as Node3D
	var want := 0.0
	if p != null and is_inside_tree():
		var local := to_local(p.global_position)
		var dx := local.x - width * 0.5
		var flat := Vector2(dx, local.z).length()
		if flat < NEAR and absf(local.y - 1.0) < 1.6:
			# away from the side he stands on; keep the side once it has started
			if absf(swing) > 0.3:
				want = OPEN * signf(swing)
			else:
				want = OPEN * (1.0 if local.z >= 0.0 else -1.0)
	if want != 0.0 and _t == 0.0:
		Sfx.play(&"door_open", -14.0)
	_t = want
	var cam := get_viewport().get_camera_3d()
	if cam != null and p != null:                             # never between the lens and the hero
		var a := to_local(cam.global_position)
		var b := to_local(p.global_position)
		var mid := Vector2(cos(swing), -sin(swing)) * width * 0.5
		var q := Geometry2D.get_closest_point_to_segment(mid, Vector2(a.x, a.z), Vector2(b.x, b.z))
		get_child(0).visible = absf(b.y - 1.0) > 2.5 or q.distance_to(mid) > width * 0.5 + 0.1
	if swing != want:
		swing = move_toward(swing, want, SPEED * delta)
		get_child(0).rotation.y = swing
