extends RefCounted
## w150: mesh helpers and the one material of the modelled detail (assets/shaders/detail_kit.gdshader): the architecture near the player, the stations and the trains.
## Surfaces are picked by a code in the vertex colour's alpha: `c(code, colour)`.

const MB := preload("res://scripts/world/mesh_builder.gd")
const Arch := preload("res://scripts/world/arch_styles.gd")
const SHADER := preload("res://assets/shaders/detail_kit.gdshader")

const PAINT := 10
const GLASS := 11
const LAMP := 12
const CLOTH := 13
const RUBBER := 14
const STEEL := 15
const COACH := 16
const ROOM := 17
const SCREEN := 18
const PLANT := 19

static var _mats: Array = []


static func c(code: int, col: Color) -> Color:
	return Color(col.r, col.g, col.b, (float(code) + 3.0) / 24.0)


## A material of the kit, kept up to date with the tier (`retier`).
static func material(night_dim := 0.34) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"night_dim", night_dim)
	_mats.append(weakref(m))
	_bind(m)
	return m


static func _bind(m: ShaderMaterial) -> void:
	Arch.apply(m, Game.quality)
	CitySunShadow.apply(m, Game.quality, LowPlus.on())
	m.set_shader_parameter(&"tier", float(Game.quality))
	m.set_shader_parameter(&"metal_a", SurfaceTextures.tex("world:metal_a", Game.quality) if Game.quality > 0 else null)
	m.set_shader_parameter(&"metal_k", 1.0 if Game.quality > 0 and SurfaceTextures.taps(Game.quality) > 0 else 0.0)


static func retier() -> void:
	for w: WeakRef in _mats.duplicate():
		var m := w.get_ref() as ShaderMaterial
		if m == null:
			_mats.erase(w)
		else:
			_bind(m)


## A moulding: the profile (x = out, y = up), run along x from `u0` to `u1`. `m0` / `m1`: mitre at the ends (1 = the corner of a block: the moulding runs on round it, 0 = cut straight).
static func mould(b: MB, prof: PackedVector2Array, u0: float, u1: float, col: Color, m0 := 0.0, m1 := 0.0, o := Vector3.ZERO) -> void:
	for i in prof.size() - 1:
		var p := prof[i]
		var q := prof[i + 1]
		var d := q - p
		if d.length() < 0.001:
			continue
		var n := Vector3(0.0, -d.x, d.y).normalized()
		b.quad(o + Vector3(u0 - p.x * m0, p.y, p.x), o + Vector3(u1 + p.x * m1, p.y, p.x), o + Vector3(u1 + q.x * m1, q.y, q.x), o + Vector3(u0 - q.x * m0, q.y, q.x), n, col)
	if m0 < 0.5 or m1 < 0.5:                                    # straight ends get a cap: a fan over the profile and the wall
		var y0 := prof[0].y
		for i in range(0, prof.size() - 1):
			var p2 := prof[i]
			var q2 := prof[i + 1]
			if absf(q2.y - p2.y) < 0.001:
				continue
			if m0 < 0.5:
				b.quad(o + Vector3(u0, p2.y, 0), o + Vector3(u0, p2.y, p2.x), o + Vector3(u0, q2.y, q2.x), o + Vector3(u0, q2.y, 0), Vector3.LEFT, col)
			if m1 < 0.5:
				b.quad(o + Vector3(u1, p2.y, 0), o + Vector3(u1, p2.y, p2.x), o + Vector3(u1, q2.y, q2.x), o + Vector3(u1, q2.y, 0), Vector3.RIGHT, col)
		y0 = 0.0


## A round column with base and capital standing at `at`, `h` high.
static func column(b: MB, at: Vector3, r: float, h: float, col: Color, seg := 10) -> void:
	b.box(at + Vector3(0, 0.11, 0), Vector3(r * 2.7, 0.22, r * 2.7), col)
	b.cylinder(at + Vector3(0, 0.22, 0), r * 1.18, 0.14, seg, col, r)
	b.cylinder(at + Vector3(0, 0.36, 0), r, h - 0.82, seg, col, r * 0.86, false)
	b.cylinder(at + Vector3(0, h - 0.46, 0), r * 0.86, 0.22, seg, col, r * 1.3, false)
	b.box(at + Vector3(0, h - 0.12, 0), Vector3(r * 2.8, 0.24, r * 2.8), col)


## A tube through points (rails, pipes, cables, bogie frames): `seg` sides, smooth.
static func tube(b: MB, pts: PackedVector3Array, r: float, col: Color, seg := 6) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var d := pts[i + 1] - a
		var l := d.length()
		if l < 0.001:
			continue
		var s := b.verts.size()
		b.cylinder(Vector3.ZERO, r, l, seg, col, -1.0, i == pts.size() - 2, false)
		var y := d / l
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		b.xform_from(s, Transform3D(Basis(x, y, x.cross(y)), a))


## A curved surface between two rows of points (same count), smooth across the rows when `smooth`.
static func loft(b: MB, rows: Array, col: Color, closed := false, flat_rows := false) -> void:
	var n: int = (rows[0] as PackedVector3Array).size()
	var nr: Array = []
	for i in rows.size():
		var ns := PackedVector3Array()
		for j in n:
			var j0 := (j - 1 + n) % n if closed else maxi(j - 1, 0)
			var j1 := (j + 1) % n if closed else mini(j + 1, n - 1)
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, rows.size() - 1)
			var du: Vector3 = rows[i][j1] - rows[i][j0]
			var dv: Vector3 = rows[i1][j] - rows[i0][j]
			ns.append(du.cross(dv).normalized())
		nr.append(ns)
	for i in rows.size() - 1:
		for j in (n if closed else n - 1):
			var k := (j + 1) % n
			var q := [rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]]
			var fn := ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[3] as Vector3) - (q[0] as Vector3))
			if fn.length() < 1e-9:
				fn = ((q[2] as Vector3) - (q[1] as Vector3)).cross((q[3] as Vector3) - (q[1] as Vector3))
			fn = fn.normalized()
			var nn := [nr[i][j], nr[i][k], nr[i + 1][k], nr[i + 1][j]]
			var ids := PackedInt32Array()
			for m in 4:
				var nv: Vector3 = nn[m]
				ids.append(b.vertex(q[m], fn if (flat_rows or nv.length() < 0.5) else nv, col))
			# Godot fronts are clockwise: seen from the side the normal points to
			b.tri(ids[0], ids[2], ids[1])
			b.tri(ids[0], ids[3], ids[2])
