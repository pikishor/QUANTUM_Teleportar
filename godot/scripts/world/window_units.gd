class_name WindowUnits
extends RefCounted
## w150: real window frames, mullions, transoms, sills, heads and the stone rings of round-headed windows, on the recessed windows of the buildings nearest the camera (MED and up; LOW keeps
## the painted frames in its real recesses). Two MultiMeshes, two draw calls at most; the windows of a wall are listed once and joined when FacadeRelief's window moves.

const Arch := preload("res://scripts/world/arch_styles.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const MB := preload("res://scripts/world/mesh_builder.gd")
const SHADER := preload("res://assets/shaders/window_units.gdshader")
const RADIUS: Array[float] = [0.0, 17.0, 34.0]
const RADIUS_ULTRA := 120.0
const CAP: Array[int] = [0, 170, 440]
const CAP_ULTRA := 5000
const STRIDE := 20
## frame colour per style
const FRAME: Array[Color] = [Color(0.72, 0.70, 0.64), Color(0.10, 0.12, 0.12), Color(0.78, 0.76, 0.70), Color(0.40, 0.29, 0.13), Color(0.14, 0.14, 0.15), Color(0.12, 0.13, 0.14),
	Color(0.5, 0.52, 0.54), Color(0.2, 0.21, 0.23), Color(0.16, 0.26, 0.24), Color(0.80, 0.78, 0.72), Color(0.50, 0.54, 0.52), Color(0.1, 0.1, 0.11)]
const BARS: Array[Vector2] = [Vector2(-1, 1), Vector2(-3, 2), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, 0), Vector2(0.0, 0), Vector2(-3, 1), Vector2(-1, 1), Vector2(-1, 1), Vector2(-1, 0)]

var units: MultiMeshInstance3D
var rings: MultiMeshInstance3D
var materials: Array[ShaderMaterial] = []
var radius := 0.0
var cap := 0
var shown := 0
var shown_rings := 0
var unit_tris := 0
var ring_tris := 0
var _city: City
var _lists := {}


static func _bar(b: MB, x0: Vector2, x1: Vector2, y0: Vector2, y1: Vector2, z0: float, z1: float, part: float, k := 0.0, sides := 15) -> void:
	# corners as (share, metres); sides 1 right 2 left 4 top 8 bottom
	b.uv2 = Vector2(part, k)
	var v := func(x: Vector2, y: Vector2, z: float) -> Array: return [Vector3(x.x, y.x, z), Vector2(x.y, y.y)]
	var q := func(a: Array, c: Array, d: Array, e: Array, n: Vector3) -> void:
		b.quad(a[0] + Vector3(a[1].x, a[1].y, 0) * 0.0001, c[0] + Vector3(c[1].x, c[1].y, 0) * 0.0001, d[0] + Vector3(d[1].x, d[1].y, 0) * 0.0001, e[0] + Vector3(e[1].x, e[1].y, 0) * 0.0001, n, Color.WHITE,
			Vector2.ZERO, b.uv2, PackedVector2Array([a[1], c[1], d[1], e[1]]))
	q.call(v.call(x0, y0, z1), v.call(x1, y0, z1), v.call(x1, y1, z1), v.call(x0, y1, z1), Vector3.BACK)
	if sides & 1:
		q.call(v.call(x1, y0, z1), v.call(x1, y0, z0), v.call(x1, y1, z0), v.call(x1, y1, z1), Vector3.RIGHT)
	if sides & 2:
		q.call(v.call(x0, y0, z0), v.call(x0, y0, z1), v.call(x0, y1, z1), v.call(x0, y1, z0), Vector3.LEFT)
	if sides & 4:
		q.call(v.call(x0, y1, z1), v.call(x1, y1, z1), v.call(x1, y1, z0), v.call(x0, y1, z0), Vector3.UP)
	if sides & 8:
		q.call(v.call(x0, y0, z0), v.call(x1, y0, z0), v.call(x1, y0, z1), v.call(x0, y0, z1), Vector3.DOWN)


## Winding is decided from the corners: a bar's own thickness is in the UV, so a tenth of a millimetre of it goes into the positions (MeshBuilder.quad needs an area).
static func unit_mesh() -> ArrayMesh:
	var b := MB.new()
	var L := -0.5
	var R := 0.5
	var t := 0.075
	_bar(b, Vector2(L, -0.01), Vector2(L, t), Vector2(L, 0), Vector2(R, 0), 0.0, 0.09, 0.0, 0.0, 1)
	_bar(b, Vector2(R, -t), Vector2(R, 0.01), Vector2(L, 0), Vector2(R, 0), 0.0, 0.09, 0.0, 0.0, 2)
	_bar(b, Vector2(L, 0), Vector2(R, 0), Vector2(R, -t), Vector2(R, 0.01), 0.0, 0.09, 0.0, 0.0, 8)
	_bar(b, Vector2(L, 0), Vector2(R, 0), Vector2(L, -0.01), Vector2(L, t), 0.0, 0.09, 0.0, 0.0, 4)
	for k in 3:
		_bar(b, Vector2(0, -0.028), Vector2(0, 0.028), Vector2(L, 0), Vector2(R, 0), 0.0, 0.07, 1.0, float(k), 3)
	for k in 2:
		_bar(b, Vector2(L, 0), Vector2(R, 0), Vector2(0, -0.028), Vector2(0, 0.028), 0.0, 0.07, 2.0, float(k), 12)
	_bar(b, Vector2(L, -0.16), Vector2(R, 0.16), Vector2(L, -0.15), Vector2(L, 0.0), 0.0, 1.0, 3.0, 0.0, 15)
	_bar(b, Vector2(L, -0.12), Vector2(R, 0.12), Vector2(R, 0.0), Vector2(R, 0.22), 0.0, 1.0, 4.0, 0.0, 15)
	return b.build(null, true, true)


static func ring_mesh(seg := 9) -> ArrayMesh:
	var b := MB.new()
	for s in seg:
		var a0 := PI * float(s) / float(seg)
		var a1 := PI * float(s + 1) / float(seg)
		var p0 := Vector2(cos(a0), sin(a0))
		var p1 := Vector2(cos(a1), sin(a1))
		var m := (p0 + p1) * 0.5
		# the reveal under the ring (seen from below), the face of the ring, its outer edge
		b.quad(Vector3(p0.x, p0.y, 0), Vector3(p1.x, p1.y, 0), Vector3(p1.x, p1.y, 1), Vector3(p0.x, p0.y, 1), Vector3(-m.x, -m.y, 0).normalized(), Color.WHITE, Vector2.ZERO)
		var o := 1.0001
		b.quad(Vector3(p0.x, p0.y, 1), Vector3(p1.x, p1.y, 1), Vector3(p1.x * o, p1.y * o, 1), Vector3(p0.x * o, p0.y * o, 1), Vector3.BACK, Color.WHITE, Vector2.ZERO, Vector2.ZERO,
			PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2(0.20, 0), Vector2(0.20, 0)]))
		b.quad(Vector3(p0.x, p0.y, 0.6), Vector3(p1.x, p1.y, 0.6), Vector3(p1.x, p1.y, 1), Vector3(p0.x, p0.y, 1), Vector3(m.x, m.y, 0).normalized(), Color.WHITE, Vector2(0.20, 0))
	return b.build(null, true, true)


func setup(city: City, parent: Node3D, data: Texture2D) -> void:
	_city = city
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = unit_mesh() if k == 0 else ring_mesh()
		mm.instance_count = CAP_ULTRA if Game.ultra else CAP[2]
		mm.visible_instance_count = 0
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter(&"relief_data", data)
		m.set_shader_parameter(&"ring", k == 1)
		var fc: Array[Vector4] = []
		for c in FRAME:
			fc.append(Vector4(c.r, c.g, c.b, 1.0))
		m.set_shader_parameter(&"frame_col", fc)
		m.set_shader_parameter(&"bars", BARS)
		materials.append(m)
		var n := MultiMeshInstance3D.new()
		n.name = "WindowUnits" if k == 0 else "WindowRings"
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.custom_aabb = AABB(Vector3(-City.AABB_R, -4.0, -City.AABB_R), Vector3(2.0 * City.AABB_R, 140.0, 2.0 * City.AABB_R))
		n.visible = false
		parent.add_child(n)
		if k == 0:
			units = n
			unit_tris = 66
		else:
			rings = n
			ring_tris = 54


func set_tier(tier: int, relief_radius: float) -> void:
	radius = 0.0 if relief_radius <= 0.0 else Ultra.pick(RADIUS[clampi(tier, 0, 2)], RADIUS_ULTRA)
	cap = CAP_ULTRA if Ultra.on() else CAP[clampi(tier, 0, 2)]
	for n: MultiMeshInstance3D in [units, rings]:
		if n.multimesh.instance_count != maxi(cap, 1):
			n.multimesh.instance_count = maxi(cap, 1)
		n.multimesh.visible_instance_count = 0
		n.visible = false
	for m in materials:
		Arch.apply(m, tier)
		m.set_shader_parameter(&"arch_a", null)
		CitySunShadow.apply(m, tier, false)


## The windows of the walls of `picks` ([distance, lot, face bits], nearest first).
func rebuild(picks: Array) -> void:
	if radius <= 0.0:
		return
	var buf := PackedFloat32Array()
	var rb := PackedFloat32Array()
	for p: Array in picks:
		if float(p[0]) > radius:
			break
		var st: int = _city.building_data[int(p[1])].arch
		for f in 4:
			if int(p[2]) & (1 << f):
				var l := windows(int(p[1]), f)
				if buf.size() + l.size() > cap * STRIDE:
					l = l.slice(0, cap * STRIDE - buf.size())
				buf.append_array(l)
				if float(Arch.TABLE[st]["arch"]) > 0.5 and rb.size() + l.size() <= cap * STRIDE:
					rb.append_array(l)
	_fill(units, buf)
	_fill(rings, rb)
	shown = buf.size() / STRIDE
	shown_rings = rb.size() / STRIDE


func _fill(n: MultiMeshInstance3D, buf: PackedFloat32Array) -> void:
	var c := buf.size() / STRIDE
	n.visible = c > 0
	if c == 0:
		return
	buf.resize(n.multimesh.instance_count * STRIDE)
	n.multimesh.buffer = buf
	n.multimesh.visible_instance_count = c


## Every window of one wall side of a building, lowest floors first. Made once.
func windows(i: int, f: int) -> PackedFloat32Array:
	var key := i * 4 + f
	if _lists.has(key):
		return _lists[key]
	if _lists.size() > 400:
		_lists.clear()
	var out := PackedFloat32Array()
	var b = _city.building_data[i]
	var st: int = b.arch
	if st != Arch.GLASS and st != Arch.EXO:
		var lot: CityLayout.Lot = b.lot
		var n: Vector3 = FacadeRelief.FACE_N[f]
		var t: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][f]
		for pi in (BM.CLASSES[b.cls] as Array).size():
			var p: Array = BM.CLASSES[b.cls][pi]
			var x0: float = p[0] * lot.w
			var x1: float = p[1] * lot.w
			var z0: float = p[2] * lot.d
			var z1: float = p[3] * lot.d
			var cu := BM.cut(b.cls, pi)                                # cut or rounded corners: the wall runs between them
			if f < 2:
				z0 += cu.y * lot.d
				z1 -= cu.y * lot.d
			else:
				x0 += cu.x * lot.w
				x1 -= cu.x * lot.w
			var y0: float = p[4] * lot.h
			var y1: float = p[5] * lot.h
			var fw := (z1 - z0) if f < 2 else (x1 - x0)
			var o: Vector3 = Vector3(lot.cx, 0.0, lot.cz) + [Vector3(x1, 0, z1), Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x1, 0, z0)][f]
			var g := Arch.grid(st, fw, y1 - y0, y0 < 0.5)
			var win: Vector4 = Arch.TABLE[st]["win"]
			var ww := (win.z - win.x) * float(g["cw"])
			var wh := (win.w - win.y) * float(g["fh"])
			for k: int in int(g["nfl"]):
				for c: int in int(g["ncol"]):
					var at: Vector3 = o + t * ((float(c) + (win.x + win.z) * 0.5) * float(g["cw"])) + Vector3(0.0, y0 + float(g["gh"]) + (float(k) + (win.y + win.w) * 0.5) * float(g["fh"]), 0.0)
					out.append_array(PackedFloat32Array([t.x, 0.0, n.x, at.x, 0.0, 1.0, 0.0, at.y, t.z, 0.0, n.z, at.z, ww, wh, float(st), fposmod(float(k * 7 + c * 13 + i) * 0.381, 1.0), float(i), 0.0, 0.0, 0.0]))
	_lists[key] = out
	return out


func triangles() -> int:
	return shown * unit_tris + shown_rings * ring_tris
