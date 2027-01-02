class_name TrainArt
extends RefCounted
## w150: what the trains LOOK like (owner: "train is not detailed": box cars in flat paint). TrainKit keeps the numbers the game needs (length, colliders, doors, seats, ladders, consists);
## this builds the modelled car for a type, a livery and a tier: curved body shells with window openings and rubber frames, shaped noses, doors that slide, bogies with wheels, springs and
## brake gear, underframe boxes, roof gear, pantographs, lamps, handrails, lettering, dirt towards the rails; inside floors, lining, seats, tables, poles, straps, luggage racks with bags,
## screens, lamps, and a driver's desk. Material: detail_kit.gdshader. `car()` -> {mesh, glass (or null), leaf (door leaf mesh), leafs [{pos, side}], tris}.
## Space as in TrainKit: origin on the rail head, the nose towards -Z, 3 m wide, floor at 1.15, roof at 3.9.

const MB := preload("res://scripts/world/mesh_builder.gd")
const Kit := preload("res://scripts/world/detail_kit.gd")
const Txt := preload("res://scripts/rail/pixel_text.gd")
const F := TrainKit.FLOOR
const R := TrainKit.ROOF_Y

## livery: body, second colour, line, roof, skirt, seat, name
const LIVERY := {
	&"maglev": [Color(0.86, 0.88, 0.90), Color(0.05, 0.30, 0.62), Color(0.10, 0.75, 0.85), Color(0.62, 0.65, 0.68), Color(0.16, 0.18, 0.21), Color(0.08, 0.20, 0.42), "VAEL LINE"],
	&"express": [Color(0.55, 0.05, 0.05), Color(0.80, 0.74, 0.60), Color(0.82, 0.62, 0.18), Color(0.30, 0.31, 0.32), Color(0.10, 0.10, 0.11), Color(0.40, 0.07, 0.08), "MOUNTAIN EXPRESS"],
	&"ore": [Color(0.72, 0.38, 0.05), Color(0.10, 0.10, 0.11), Color(0.85, 0.85, 0.82), Color(0.22, 0.20, 0.19), Color(0.08, 0.08, 0.08), Color(0.2, 0.2, 0.2), "IRON RANGE"],
	&"regional": [Color(0.06, 0.24, 0.46), Color(0.86, 0.86, 0.82), Color(0.90, 0.62, 0.06), Color(0.40, 0.42, 0.44), Color(0.12, 0.13, 0.14), Color(0.10, 0.34, 0.36), "COAST LINE"],
	&"container": [Color(0.05, 0.28, 0.18), Color(0.84, 0.80, 0.68), Color(0.85, 0.60, 0.08), Color(0.20, 0.23, 0.22), Color(0.08, 0.09, 0.09), Color(0.2, 0.2, 0.2), "HARBOUR FREIGHT"],
}
const STEEL := Color(0.50, 0.51, 0.52)
const DARK := Color(0.10, 0.105, 0.11)
const BLACK := Color(0.035, 0.036, 0.04)

static var _cache := {}
static var _mat: ShaderMaterial
static var _glass_mat: StandardMaterial3D


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = Kit.material(0.82)
		_mat.set_shader_parameter(&"day_gain", 1.12)
	return _mat


static func glass_material() -> StandardMaterial3D:
	if _glass_mat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.07, 0.11, 0.14, 1.0)
		m.vertex_color_use_as_albedo = true                 # the alpha of a pane: side windows clear, windscreens dark
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.3
		m.roughness = 0.05
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glass_mat = m
	return _glass_mat


class Ctx extends RefCounted:
	var b := MB.new()
	var g := MB.new()
	var leafs: Array[Dictionary] = []
	var q := 1                          ## 0 LOW .. 3 ULTRA, -1 the far car (shell only)
	var l := 0.0
	var body: Color
	var second: Color
	var line: Color
	var roof: Color
	var skirt: Color
	var seat: Color
	var title := ""
	var num := 0
	var kind: StringName


static func car(type: StringName, kind: StringName, idx: int, q: int) -> Dictionary:
	var key := "%s/%s/%d/%d" % [type, kind, idx if q > 0 else 0, q]
	if _cache.has(key):
		return _cache[key]
	var c := Ctx.new()
	c.q = q
	c.l = TrainKit.car_len(type)
	c.kind = kind
	var lv: Array = LIVERY[kind]
	c.body = Kit.c(Kit.COACH, lv[0])
	c.second = Kit.c(Kit.COACH, lv[1])
	c.line = Kit.c(Kit.COACH, lv[2])
	c.roof = Kit.c(Kit.PAINT, lv[3])
	c.skirt = Kit.c(Kit.PAINT, lv[4])
	c.seat = Kit.c(Kit.CLOTH, lv[5])
	c.title = lv[6]
	c.num = 4070 + idx * 3 + (kind.hash() % 40) * 20
	var spec: Dictionary = TrainKit.car(type, kind)["spec"]
	match type:
		&"coach":
			_coach(c, spec, -c.l * 0.5, c.l * 0.5, false)
		&"maglev_mid":
			_coach(c, spec, -c.l * 0.5, c.l * 0.5, true)
		&"maglev_cab":
			_coach(c, spec, -c.l * 0.5 + 6.4, c.l * 0.5, true)
			_maglev_nose(c)
		&"loco_electric":
			_loco(c, true)
		&"loco_diesel":
			_loco(c, false)
		&"boxcar":
			_boxcar(c)
		&"tankcar":
			_tankcar(c)
		&"hopper":
			_hopper(c)
		&"flatcar":
			_flatcar(c, idx)
	if type == &"maglev_cab" or type == &"maglev_mid":
		_hover(c)
	else:
		_bogies(c, type)
	var m := c.b.build(material(), false, true)
	if c.q > 0 and not c.g.idx.is_empty():
		_add_surface(m, c.g, glass_material())
	var res := {"mesh": m, "leafs": c.leafs, "leaf": _leaf(c, type) if not c.leafs.is_empty() else null, "tris": (c.b.idx.size() + c.g.idx.size()) / 3}
	_cache[key] = res
	return res


static func _add_surface(m: ArrayMesh, g: MB, mat: Material) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = g.verts
	arr[Mesh.ARRAY_NORMAL] = g.norms
	arr[Mesh.ARRAY_COLOR] = g.cols
	arr[Mesh.ARRAY_INDEX] = g.idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(m.get_surface_count() - 1, mat)


static func clear(keep_q: int) -> void:
	for k: String in _cache.keys():
		if not k.ends_with("/%d" % keep_q) and not k.ends_with("/-1"):
			_cache.erase(k)


# --- the body ------------------------------------------------------------------------------------------------------------------------

## Half cross-section of a coach, from the skirt up to the middle of the roof (x out, y up).
static func _half(slim: bool) -> PackedVector2Array:
	if slim:
		return PackedVector2Array([Vector2(1.18, 0.34), Vector2(1.40, 0.62), Vector2(1.50, 1.10), Vector2(1.50, 1.95), Vector2(1.47, 2.92), Vector2(1.38, 3.30), Vector2(1.16, 3.62), Vector2(0.72, 3.83), Vector2(0.0, 3.91)])
	return PackedVector2Array([Vector2(1.42, 0.70), Vector2(1.50, 0.86), Vector2(1.50, 1.10), Vector2(1.50, 1.95), Vector2(1.49, 2.92), Vector2(1.43, 3.24), Vector2(1.24, 3.58), Vector2(0.78, 3.81), Vector2(0.0, 3.91)])


## Window openings along a side: [z0, z1] runs, between the doors.
static func _windows(z0: float, z1: float, doors: Array, slim: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var cuts: Array = [z0 + 0.55]
	for d: float in doors:
		cuts.append(d - 1.05)
		cuts.append(d + 1.05)
	cuts.append(z1 - 0.55)
	var ww := 1.95 if slim else 1.45
	for i in range(0, cuts.size(), 2):
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		var n := int(floor((b - a + 0.28) / (ww + 0.28)))
		if n < 1:
			continue
		var step := (b - a) / float(n)
		for k in n:
			out.append(Vector2(a + step * (float(k) + 0.5) - ww * 0.5, a + step * (float(k) + 0.5) + ww * 0.5))
	return out


static func _coach(c: Ctx, spec: Dictionary, z0: float, z1: float, slim: bool) -> void:
	var b := c.b
	var half := _half(slim)
	var doors: Array = spec["doors"]
	var wins := _windows(z0, z1, doors, slim)
	# the side between the sill (index 3, y 1.95) and the head (index 4, y 2.92) is cut by the windows; doors cut it from the floor to y 3.15
	var cuts: Array = []                                # [z0, z1, what] what: 0 wall, 1 window, 2 door
	var marks: Array = []
	for w in wins:
		marks.append([w.x, w.y, 1])
	for d: float in doors:
		marks.append([d - 0.85, d + 0.85, 2])
	marks.sort_custom(func(a: Array, e: Array) -> bool: return a[0] < e[0])
	var z := z0
	for m: Array in marks:
		if float(m[0]) > z + 0.001:
			cuts.append([z, m[0], 0])
		cuts.append(m)
		z = m[1]
	cuts.append([z, z1, 0])
	for sx in [-1.0, 1.0]:
		for s in half.size() - 1:
			var p := half[s]
			var q := half[s + 1]
			var nrm := Vector3(sx * (q.y - p.y), -(q.x - p.x), 0.0).normalized()
			var col := c.body
			if s <= 1:
				col = c.skirt
			elif s == 2:
				col = c.second
			elif s == 3:
				col = c.body if not slim else c.second
			elif s >= 5:
				col = c.roof
			b.uv = Vector2(0.0, 0.5 if s == 0 else (0.28 if s == 1 else (0.10 if s == 2 else 0.0)))
			var runs: Array = [[z0, z1, 0]] if s < 2 or s >= 5 else cuts
			for r: Array in runs:
				var what := int(r[2])
				if what == 2 and s >= 2 and s <= 4:
					if s == 4:                                         # over the door: a header
						b.quad(Vector3(sx * 1.45, 3.16, r[0]), Vector3(sx * 1.45, 3.16, r[1]), Vector3(sx * q.x, q.y, r[1]), Vector3(sx * q.x, q.y, r[0]), nrm, c.body)
					continue
				if what == 1 and s == 3:
					continue
				b.quad(Vector3(sx * p.x, p.y, r[0]), Vector3(sx * p.x, p.y, r[1]), Vector3(sx * q.x, q.y, r[1]), Vector3(sx * q.x, q.y, r[0]), nrm, col)
		b.uv = Vector2.ZERO
		# lines along the body, a gutter at the roof edge
		if c.q >= 0:
			for seg: Array in cuts:
				if int(seg[2]) == 2:
					continue
				var mz := (float(seg[0]) + float(seg[1])) * 0.5
				var ln := float(seg[1]) - float(seg[0])
				b.box(Vector3(sx * 1.505, 1.70, mz), Vector3(0.02, 0.09, ln), c.line, false)
			b.box(Vector3(sx * 1.45, 3.27, (z0 + z1) * 0.5), Vector3(0.06, 0.05, z1 - z0), c.skirt, true)
		# windows: rubber frame, glass set back, a tip-up vent bar
		for w in wins:
			var zc := (w.x + w.y) * 0.5
			var wl := w.y - w.x
			if c.q >= 0:
				var rb := Kit.c(Kit.RUBBER, BLACK)
				for e: Array in [[1.97, 0.07], [2.90, 0.07]]:
					b.box(Vector3(sx * 1.475, float(e[0]), zc), Vector3(0.09, float(e[1]), wl), rb, true)
				for zz in [w.x + 0.03, w.y - 0.03]:
					b.box(Vector3(sx * 1.475, 2.435, zz), Vector3(0.09, 1.0, 0.07), rb, true)
				if c.q > 0 and not slim:
					b.box(Vector3(sx * 1.46, 2.66, zc), Vector3(0.05, 0.035, wl), rb, true)
			if c.q > 0:
				c.g.quad(Vector3(sx * 1.455, 1.97, w.x), Vector3(sx * 1.455, 1.97, w.y), Vector3(sx * 1.445, 2.92, w.y), Vector3(sx * 1.445, 2.92, w.x), Vector3(sx, 0, 0), Color(1, 1, 1, 0.30))
			else:
				b.quad(Vector3(sx * 1.455, 1.97, w.x), Vector3(sx * 1.455, 1.97, w.y), Vector3(sx * 1.445, 2.92, w.y), Vector3(sx * 1.445, 2.92, w.x), Vector3(sx, 0, 0), Kit.c(Kit.ROOM, Color(0.5, 0.6, 0.7)))
		for d: float in doors:
			if c.q >= 0:
				var fr := Kit.c(Kit.STEEL, STEEL)
				for dz in [-0.88, 0.88]:
					b.box(Vector3(sx * 1.47, 2.12, d + dz), Vector3(0.12, 2.06, 0.07), fr, true)
				b.box(Vector3(sx * 1.47, 3.17, d), Vector3(0.12, 0.07, 1.84), fr, true)
				b.box(Vector3(sx * 1.53, 0.98, d), Vector3(0.28, 0.05, 1.6), Kit.c(Kit.PAINT, Color(0.80, 0.62, 0.06)), true)          # the step
				b.box(Vector3(sx * 1.52, 3.26, d), Vector3(0.04, 0.07, 0.4), Kit.c(Kit.LAMP, Color(1.0, 0.55, 0.12)), true)
				if c.q > 0:
					for dz2 in [-1.06, 1.06]:
						b.box(Vector3(sx * 1.56, 2.0, d + dz2), Vector3(0.035, 1.3, 0.035), Kit.c(Kit.PAINT, Color(0.85, 0.66, 0.08)), true)
			if c.q > 0:
				c.leafs.append({"pos": Vector3(sx * 1.50, 0.0, d - 0.43), "side": sx, "dir": -1.0})
				c.leafs.append({"pos": Vector3(sx * 1.50, 0.0, d + 0.43), "side": sx, "dir": 1.0})
		# the number and the name
		if c.q > 0:
			var rt := Vector3(0, 0, -sx)
			Txt.put(b, str(c.num), Vector3(sx * 1.512, 1.40, lerpf(z0, z1, 0.5) + 2.0 * sx), rt, 0.26, Kit.c(Kit.PAINT, Color(0.92, 0.92, 0.88)))
			if c.q > 1:
				Txt.put(b, c.title, Vector3(sx * 1.47, 3.08, (z0 + z1) * 0.5), rt, 0.20, Kit.c(Kit.PAINT, Color(0.92, 0.90, 0.80) if not slim else Color(0.05, 0.25, 0.55)))
				if not slim:
					Txt.put(b, "%d" % (1 + c.num % 2), Vector3(sx * 1.512, 1.42, float(doors[0]) - 1.5), rt, 0.42, c.line)
	# end walls with a gangway door and bellows
	for e2 in [0, 1]:
		var ze := z0 if e2 == 0 else z1
		if slim and e2 == 0 and z0 > -c.l * 0.5 + 1.0:
			continue
		var n2 := Vector3(0, 0, -1.0 if e2 == 0 else 1.0)
		for s in half.size() - 1:
			var p2 := half[s]
			var q2 := half[s + 1]
			b.quad(Vector3(-p2.x, p2.y, ze), Vector3(p2.x, p2.y, ze), Vector3(q2.x, q2.y, ze), Vector3(-q2.x, q2.y, ze), n2, c.body if s > 1 else c.skirt)
		if c.q >= 0:
			var bl := Kit.c(Kit.RUBBER, BLACK * 1.5)
			for k in 3:
				b.box(Vector3(0, 2.25, ze + n2.z * (0.07 + 0.13 * float(k))), Vector3(1.35 - 0.1 * float(k % 2), 2.35 - 0.1 * float(k % 2), 0.07), bl, true)
			for sx2 in [-1.0, 1.0]:
				b.box(Vector3(sx2 * 1.25, 1.25, ze + n2.z * 0.03), Vector3(0.2, 0.14, 0.05), Kit.c(Kit.LAMP, Color(1.0, 0.06, 0.05)), true)
				if c.q > 0:
					b.box(Vector3(sx2 * 0.95, 2.2, ze + n2.z * 0.08), Vector3(0.04, 1.5, 0.04), Kit.c(Kit.STEEL, STEEL), true)
	_roof_gear(c, z0, z1, slim)
	if c.q >= 0:
		_inside(c, spec, z0, z1, doors, wins, slim)


static func _leaf(c: Ctx, type: StringName) -> ArrayMesh:
	var b := MB.new()
	var slim := type != &"coach"
	var col := c.body if slim else c.line
	# one of two sliding leaves, 0.84 wide, its outside at +x; the pane is a dark one
	b.box(Vector3(0, 1.57, 0), Vector3(0.05, 0.86, 0.84), col, true)
	b.box(Vector3(0, 3.08, 0), Vector3(0.05, 0.14, 0.84), col, true)
	for dz in [-0.36, 0.36]:
		b.box(Vector3(0, 2.50, dz), Vector3(0.05, 1.04, 0.12), col, true)
	b.box(Vector3(0, 2.50, 0), Vector3(0.02, 1.02, 0.62), Kit.c(Kit.ROOM, Color(0.5, 0.6, 0.7)), true)
	b.box(Vector3(0.0, 2.1, 0.40), Vector3(0.065, 2.0, 0.03), Kit.c(Kit.RUBBER, BLACK), true)
	return b.build(material(), false, true)


static func _roof_gear(c: Ctx, z0: float, z1: float, slim: bool) -> void:
	if c.q < 0:
		return
	var b := c.b
	var gm := Kit.c(Kit.PAINT, Color(0.44, 0.46, 0.47))
	var l := z1 - z0
	for f in ([0.22, 0.78] if l > 15.0 else [0.5]):
		var z := lerpf(z0, z1, f)
		# an air-conditioning pod: sloped ends, grilles, two fans
		b.box(Vector3(0, R + 0.10, z), Vector3(1.9, 0.20, 2.9), gm, false)
		b.box(Vector3(0, R + 0.24, z), Vector3(1.6, 0.10, 2.5), gm, false)
		if c.q > 1:
			for k in 2:
				var zz := z + (-0.65 if k == 0 else 0.65)
				b.cylinder(Vector3(0, R + 0.28, zz), 0.42, 0.05, 12, Kit.c(Kit.STEEL, STEEL * 0.8), -1.0, false)
				b.cylinder(Vector3(0, R + 0.285, zz), 0.38, 0.005, 12, Kit.c(Kit.RUBBER, BLACK), -1.0, true)
				for a in 4:
					var s := b.verts.size()
					b.box(Vector3.ZERO, Vector3(0.72, 0.012, 0.07), Kit.c(Kit.STEEL, STEEL * 0.7), true)
					b.xform_from(s, Transform3D(Basis(Vector3.UP, PI * 0.25 * float(a) + 0.2), Vector3(0, R + 0.31, zz)))
			for sx in [-1.0, 1.0]:
				for k2 in 5:
					b.box(Vector3(sx * 0.96, R + 0.10, z - 1.1 + 0.55 * float(k2)), Vector3(0.02, 0.13, 0.42), Kit.c(Kit.RUBBER, BLACK), true)
	if c.q > 1:
		var ribs := int(l / 1.5)
		for k in ribs:                                          # pressed ribs across the roof
			var zr := z0 + 0.7 + (l - 1.4) * float(k) / float(ribs - 1)
			for sx in [-1.0, 1.0]:
				b.strut(Vector3(sx * 1.30, 3.53, zr), Vector3(sx * 0.80, 3.83, zr), 0.035, c.roof, false)
		for sx in [-1.0, 1.0]:
			b.box(Vector3(sx * 0.62, R + 0.03, (z0 + z1) * 0.5), Vector3(0.09, 0.05, l - 1.2), gm, false)


static func _inside(c: Ctx, spec: Dictionary, z0: float, z1: float, doors: Array, wins: Array[Vector2], slim: bool) -> void:
	var b := c.b
	var first := b.verts.size()
	var l := z1 - z0
	var mid := (z0 + z1) * 0.5
	var lin := Kit.c(Kit.COACH, Color(0.60, 0.57, 0.50) if not slim else Color(0.60, 0.63, 0.66))
	var low := Kit.c(Kit.COACH, Color(0.42, 0.28, 0.17) if not slim else Color(0.30, 0.34, 0.40))
	# floor with a runner and yellow door areas
	b.quad(Vector3(-1.40, F, z0 + 0.1), Vector3(1.40, F, z0 + 0.1), Vector3(1.40, F, z1 - 0.1), Vector3(-1.40, F, z1 - 0.1), Vector3.UP, Kit.c(Kit.RUBBER, Color(0.24, 0.25, 0.27)))
	b.quad(Vector3(-0.34, F + 0.006, z0 + 0.3), Vector3(0.34, F + 0.006, z0 + 0.3), Vector3(0.34, F + 0.006, z1 - 0.3), Vector3(-0.34, F + 0.006, z1 - 0.3), Vector3.UP, Kit.c(Kit.CLOTH, Color(0.16, 0.18, 0.22) if slim else Color(0.34, 0.10, 0.08)))
	for d: float in doors:
		for sx in [-1.0, 1.0]:
			b.quad(Vector3(sx * 0.95, F + 0.008, d - 0.8), Vector3(sx * 1.40, F + 0.008, d - 0.8), Vector3(sx * 1.40, F + 0.008, d + 0.8), Vector3(sx * 0.95, F + 0.008, d + 0.8), Vector3.UP, Kit.c(Kit.PAINT, Color(0.75, 0.56, 0.06)))
	# ceiling: a curved lining with two lamp strips and a channel
	var cs := [Vector2(-1.38, 3.05), Vector2(-1.20, 3.40), Vector2(-0.70, 3.62), Vector2(0.70, 3.62), Vector2(1.20, 3.40), Vector2(1.38, 3.05)]
	for k in 5:
		var p: Vector2 = cs[k]
		var q: Vector2 = cs[k + 1]
		var n := Vector3((q.y - p.y), -(q.x - p.x), 0.0).normalized()
		b.quad(Vector3(p.x, p.y, z0 + 0.1), Vector3(q.x, q.y, z0 + 0.1), Vector3(q.x, q.y, z1 - 0.1), Vector3(p.x, p.y, z1 - 0.1), n, lin)
	b.uv = Vector2(0.55, 0.0)                                 # the lamps burn by day too
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.62, 3.60, mid), Vector3(0.11, 0.05, l - 1.6), Kit.c(Kit.LAMP, Color(0.90, 0.80, 0.66)), true)
	b.uv = Vector2.ZERO
	b.box(Vector3(0, 3.61, mid), Vector3(0.34, 0.06, l - 1.0), Kit.c(Kit.PAINT, Color(0.50, 0.50, 0.48)), true)
	# side lining: a panel under the windows, posts between them, a rail; it stops at the doors
	for sx in [-1.0, 1.0]:
		var n3 := Vector3(-sx, 0, 0)
		var edges: Array = [z0 + 0.1]
		for d: float in doors:
			edges.append(d - 0.9)
			edges.append(d + 0.9)
		edges.append(z1 - 0.1)
		for k in range(0, edges.size(), 2):
			var a: float = edges[k]
			var e: float = edges[k + 1]
			b.quad(Vector3(sx * 1.39, F, a), Vector3(sx * 1.39, F, e), Vector3(sx * 1.39, 1.98, e), Vector3(sx * 1.39, 1.98, a), n3, low)
			b.quad(Vector3(sx * 1.39, 2.90, a), Vector3(sx * 1.39, 2.90, e), Vector3(sx * 1.38, 3.06, e), Vector3(sx * 1.38, 3.06, a), n3, lin)
			b.box(Vector3(sx * 1.37, 1.99, (a + e) * 0.5), Vector3(0.08, 0.05, e - a), Kit.c(Kit.PAINT, Color(0.60, 0.60, 0.57)), true)
			var z := a
			for w in wins + [Vector2(e, e)]:
				if w.x < a - 0.01 or w.x > e + 0.01:
					continue
				if w.x > z + 0.01:
					b.quad(Vector3(sx * 1.39, 1.98, z), Vector3(sx * 1.39, 1.98, w.x), Vector3(sx * 1.39, 2.90, w.x), Vector3(sx * 1.39, 2.90, z), n3, lin)
				z = maxf(z, w.y)
		# luggage rack over the windows, bags on it
		for k in range(0, edges.size(), 2):
			var a2: float = float(edges[k]) + 0.15
			var e3: float = float(edges[k + 1]) - 0.15
			if e3 - a2 < 1.2 or c.q < 1:
				continue
			var st := Kit.c(Kit.STEEL, STEEL)
			for x in [1.28, 1.14, 1.00, 0.88]:
				b.box(Vector3(sx * float(x), 2.98 + (1.28 - float(x)) * 0.12, (a2 + e3) * 0.5), Vector3(0.025, 0.025, e3 - a2), st, true)
			var zb := a2
			while zb < e3:
				b.strut(Vector3(sx * 1.36, 2.93, zb), Vector3(sx * 0.86, 3.03, zb), 0.03, st, false)
				zb += 1.2
			var h := int(absf(a2) * 37.0) + c.num
			zb = a2 + 0.3
			while zb < e3 - 0.6:
				h = (h * 1103515245 + 12345) & 0x7fffffff
				if h % 100 < 55:
					var bw := 0.34 + 0.28 * float(h % 7) / 7.0
					var bc: Color = [Color(0.45, 0.10, 0.08), Color(0.12, 0.16, 0.30), Color(0.20, 0.20, 0.20), Color(0.42, 0.30, 0.15), Color(0.10, 0.30, 0.25)][(h / 7) % 5]
					b.box(Vector3(sx * 1.10, 3.17, zb + bw * 0.5), Vector3(0.36, 0.25, bw), Kit.c(Kit.CLOTH, bc), true)
					b.box(Vector3(sx * 0.915, 3.17, zb + bw * 0.5), Vector3(0.02, 0.04, 0.16), Kit.c(Kit.RUBBER, BLACK), true)
				zb += 0.95
	# seats: pairs on both sides of the aisle, every other pair turned round a table
	var rows: Array = []
	for sp: Vector3 in spec["seats"]:
		rows.append(sp)
	for i in rows.size():
		var sp: Vector3 = rows[i]
		if sp.z < z0 or sp.z > z1 or (c.q < 1 and (i / 2) % 2 == 1):
			continue
		var back := 1.0 if (i / 2) % 2 == 0 else -1.0
		_seat(c, Vector3(sp.x, F, sp.z), back)
		if c.q > 0 and (i / 2) % 4 == 1:
			b.box(Vector3(signf(sp.x) * 1.15, F + 0.72, sp.z + 0.58), Vector3(0.42, 0.035, 0.40), Kit.c(Kit.PAINT, Color(0.55, 0.42, 0.28)), true)
			b.box(Vector3(signf(sp.x) * 1.15, F + 0.36, sp.z + 0.58), Vector3(0.05, 0.72, 0.05), Kit.c(Kit.STEEL, STEEL), false)
	# by the doors: glass screens, poles; along the aisle a grab rail with straps; a screen at each end
	var stl := Kit.c(Kit.STEEL, Color(0.66, 0.67, 0.66))
	for d: float in doors:
		for sx in [-1.0, 1.0]:
			for dz in ([-1.0, 1.0] if c.q > 0 else [1.0]):
				b.cylinder(Vector3(sx * 0.80, F, d + dz * 1.0), 0.022, 2.42, 6 if c.q > 0 else 4, Kit.c(Kit.PAINT, Color(0.85, 0.66, 0.08)), -1.0, false)
				if c.q > 0:
					b.box(Vector3(sx * 1.10, F + 0.55, d + dz * 1.0), Vector3(0.56, 1.05, 0.025), Kit.c(Kit.PAINT, Color(0.34, 0.37, 0.40)), true)
					c.g.quad(Vector3(sx * 0.82, F + 1.08, d + dz), Vector3(sx * 1.38, F + 1.08, d + dz), Vector3(sx * 1.38, F + 1.8, d + dz), Vector3(sx * 0.82, F + 1.8, d + dz), Vector3(0, 0, dz), Color(1, 1, 1, 0.22))
			b.cylinder(Vector3(sx * 0.0, F, d + sx * 0.45), 0.022, 2.46, 6, stl, -1.0, false)
	for sx in [-1.0, 1.0]:
		if c.q > 1:
			b.box(Vector3(sx * 0.42, 3.28, mid), Vector3(0.03, 0.03, l - 2.0), stl, true)
			var zs := z0 + 1.3
			while zs < z1 - 1.2:
				b.box(Vector3(sx * 0.42, 3.15, zs), Vector3(0.03, 0.24, 0.012), Kit.c(Kit.RUBBER, BLACK), true)
				for p2: Array in [[0.0, 2.94, 0.16, 0.025], [-0.07, 2.99, 0.025, 0.11], [0.07, 2.99, 0.025, 0.11]]:
					b.box(Vector3(sx * 0.42, float(p2[1]), zs + float(p2[0])), Vector3(0.022, float(p2[3]), float(p2[2])), Kit.c(Kit.PAINT, Color(0.80, 0.78, 0.72)), true)
				zs += 0.62 if c.q > 1 else 1.3
	for e in [0, 1]:                                         # the end walls inside: a door with a window, a screen, a notice, an extinguisher
		var ze := z0 + 0.11 if e == 0 else z1 - 0.11
		var nz := 1.0 if e == 0 else -1.0
		b.quad(Vector3(-1.39, F, ze), Vector3(1.39, F, ze), Vector3(1.39, 3.4, ze), Vector3(-1.39, 3.4, ze), Vector3(0, 0, nz), lin)
		b.box(Vector3(0, F + 1.02, ze + nz * 0.03), Vector3(0.84, 2.04, 0.05), Kit.c(Kit.PAINT, Color(0.44, 0.47, 0.50)), true)
		b.box(Vector3(0, F + 1.42, ze + nz * 0.06), Vector3(0.52, 0.80, 0.02), Kit.c(Kit.GLASS, Color(0.5, 0.6, 0.7)), true)
		b.uv = Vector2(float(e) + 0.3, 0.0)
		b.box(Vector3(0, 3.32, ze + nz * 0.05), Vector3(1.3, 0.28, 0.06), Kit.c(Kit.PAINT, DARK), true)
		if c.q > 0:
			Txt.put(b, ["NEXT STOP CENTRAL", "MIND THE GAP"][e], Vector3(0, 3.32, ze + nz * 0.086), Vector3(nz, 0, 0), 0.11, Kit.c(Kit.LAMP, Color(1.0, 0.58, 0.10)))
		b.box(Vector3(0.92, F + 1.55, ze + nz * 0.04), Vector3(0.5, 0.7, 0.02), Kit.c(Kit.SCREEN, Color(0.25, 0.75, 0.95)), true)
		b.uv = Vector2.ZERO
		b.cylinder(Vector3(-0.95, F + 0.45, ze + nz * 0.12), 0.07, 0.42, 8, Kit.c(Kit.PAINT, Color(0.70, 0.05, 0.04)), 0.05)
		b.box(Vector3(-1.1, F + 1.6, ze + nz * 0.04), Vector3(0.34, 0.5, 0.02), Kit.c(Kit.PAINT, Color(0.85, 0.82, 0.70)), true)
	_room_light(b, first, 0.34)


## What stands inside a lit car or cab carries the light of its lamps (UV.x, detail_kit.gdshader): the sky does not reach in there.
static func _room_light(b: MB, first: int, k: float) -> void:
	for i in range(first, b.uvs.size()):
		b.uvs[i].x = maxf(b.uvs[i].x, k)


static func _seat(c: Ctx, at: Vector3, back: float) -> void:
	var b := c.b
	var sx := signf(at.x)
	var fr := Kit.c(Kit.PAINT, Color(0.30, 0.31, 0.33))
	var head := Kit.c(Kit.CLOTH, Color(0.72, 0.70, 0.64))
	for k in (2 if c.q > 0 else 1):
		var x := sx * ((1.12 if k == 0 else 0.62) if c.q > 0 else 0.9)
		var w := 0.45 if c.q > 0 else 0.95
		if c.q > 0:
			b.box(Vector3(x, at.y + 0.44, at.z), Vector3(w, 0.10, 0.48), c.seat, true)
			b.box(Vector3(x, at.y + 0.39, at.z), Vector3(w * 0.9, 0.05, 0.44), fr, true)
			var s := b.verts.size()
			b.box(Vector3(0, 0.36, 0), Vector3(w, 0.72, 0.10), c.seat, true)
			b.box(Vector3(0, 0.36, 0.065), Vector3(w * 0.96, 0.70, 0.03), fr, true)
			b.box(Vector3(0, 0.64, -0.03), Vector3(w * 0.72, 0.18, 0.11), head, true)
			b.xform_from(s, Transform3D(Basis(Vector3.UP, 0.0 if back > 0.0 else PI) * Basis(Vector3.RIGHT, 0.16), Vector3(x, at.y + 0.48, at.z + back * 0.24)))
			if k == 1:
				b.box(Vector3(x - sx * (w * 0.5 + 0.03), at.y + 0.62, at.z), Vector3(0.05, 0.05, 0.42), fr, true)
				b.box(Vector3(x - sx * (w * 0.5 + 0.03), at.y + 0.50, at.z + back * 0.16), Vector3(0.05, 0.24, 0.05), fr, true)
		else:
			b.box(Vector3(x, at.y + 0.42, at.z), Vector3(w, 0.12, 0.5), c.seat, false)
			b.box(Vector3(x, at.y + 0.82, at.z + back * 0.25), Vector3(w, 0.76, 0.1), c.seat, true)
	b.box(Vector3(sx * 0.88, at.y + 0.18, at.z), Vector3(0.7, 0.05, 0.08), fr, true)
	b.box(Vector3(sx * 0.70, at.y + 0.09, at.z), Vector3(0.08, 0.18, 0.3), fr, false)


# --- noses ------------------------------------------------------------------------------------------------------------------------------

## The maglev's nose: the coach section flows into a long low beak; black windscreen, slim lamps, the driver behind the glass.
static func _maglev_nose(c: Ctx) -> void:
	var b := c.b
	var zb := -c.l * 0.5 + 6.4
	var half := _half(true)
	var n := half.size()
	var rows: Array = []
	var steps := 12 if c.q > 0 else 7
	for i in steps + 1:
		var t := float(i) / float(steps)                     # 0 at the coach, 1 at the tip
		var z := zb - 6.4 * t
		var wide := sqrt(maxf(1.0 - pow(t, 2.6), 0.0)) * 0.90 + 0.10 * (1.0 - t)
		var top := lerpf(3.91, 1.18, pow(smoothstep(0.0, 1.0, t), 0.9) * 0.72 + 0.28 * t * t)
		var bot := lerpf(0.34, 0.62, t * t)
		var r := PackedVector3Array()
		for j in range(n - 1, -1, -1):
			var p := half[j]
			r.append(Vector3(-p.x * wide, lerpf(bot, top, (p.y - 0.34) / 3.57), z))
		for j in range(1, n):
			pass
		var full := PackedVector3Array()
		for j in n:
			full.append(Vector3(-half[j].x * wide, lerpf(bot, top, (half[j].y - 0.34) / 3.57), z))
		for j in range(n - 2, -1, -1):
			full.append(Vector3(half[j].x * wide, lerpf(bot, top, (half[j].y - 0.34) / 3.57), z))
		rows.append(full)
	_loft_paint(b, rows, func(i: int, j: int) -> Color:
		var k := j if j < n - 1 else 2 * n - 3 - j           # the strip's index in the half section
		var t2 := (float(i) + 0.5) / float(steps)
		if t2 > 0.14 and t2 < 0.52 and k >= 4:
			return PANE if c.q > 0 else Kit.c(Kit.GLASS, Color(0.3, 0.4, 0.5))
		if k <= 1:
			return c.skirt
		if k == 2 or (k == 3 and t2 < 0.8):
			return c.second
		return c.body, c.g)
	_cab_room(c, Vector3(-1.02, F - 0.12, zb - 3.7), Vector3(1.02, 3.30, zb - 0.12), Vector3(0.0, F - 0.07, zb - 1.95))
	# lamps along the cheeks, a light bar under the beak
	for sx in [-1.0, 1.0]:
		for k in 4:
			var t3 := 0.80 + 0.035 * float(k)
			var z2 := zb - 6.4 * t3
			var wide2 := sqrt(maxf(1.0 - pow(t3, 2.6), 0.0)) * 0.90 + 0.10 * (1.0 - t3)
			b.uv = Vector2(0.9, 0.0)
			b.box(Vector3(sx * (1.47 * wide2 + 0.01), 1.28 - 0.02 * float(k), z2), Vector3(0.06, 0.09, 0.19), Kit.c(Kit.LAMP, Color(0.86, 0.94, 1.0)), true)
			b.uv = Vector2.ZERO
		b.box(Vector3(sx * 1.503, 1.55, zb + 1.2), Vector3(0.02, 0.05, 2.2), c.line, true)
	if c.q > 0:
		Txt.put(b, "V-%d" % (c.num % 90 + 10), Vector3(1.512, 1.38, zb + 1.6), Vector3(0, 0, -1), 0.24, Kit.c(Kit.PAINT, Color(0.92, 0.94, 0.96)))
		Txt.put(b, "V-%d" % (c.num % 90 + 10), Vector3(-1.512, 1.38, zb + 1.6), Vector3(0, 0, 1), 0.24, Kit.c(Kit.PAINT, Color(0.92, 0.94, 0.96)))


## A loft whose strips pick their own colour (i = row, j = strip).
static func _loft_paint(b: MB, rows: Array, pick: Callable, g: MB = null) -> void:
	var n: int = (rows[0] as PackedVector3Array).size()
	var centre := Vector3.ZERO
	for i in rows.size() - 1:
		var ya := 0.0                                              # the middle of this section: what is outward is judged from there
		for v: Vector3 in rows[i]:
			ya += v.y
		centre = Vector3(0, ya / float(n), (rows[i][0] as Vector3).z)
		for j in n - 1:
			var p: Array = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
			var col: Color = pick.call(i, j)
			if col.r < -0.5:                                        # a pane: see-through (the cab is behind it)
				if g != null:
					g.quad(p[0], p[1], p[2], p[3], (mid - centre).normalized(), Color(1, 1, 1, 0.86))
				continue
			var ids := PackedInt32Array()
			for m: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var ri: int = m[0]
				var rj: int = m[1]
				var du: Vector3 = rows[ri][mini(rj + 1, n - 1)] - rows[ri][maxi(rj - 1, 0)]
				var dv: Vector3 = rows[mini(ri + 1, rows.size() - 1)][rj] - rows[maxi(ri - 1, 0)][rj]
				var nn := du.cross(dv)
				if nn.length() < 1e-7:
					nn = (rows[ri][rj] as Vector3) - centre
				nn = nn.normalized()
				if nn.dot(mid - centre) < 0.0:
					nn = -nn
				ids.append(b.vertex(rows[ri][rj], nn, col))
			var gn: Vector3 = ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]) + ((p[2] as Vector3) - p[0]).cross((p[3] as Vector3) - p[0])
			if gn.dot(mid - centre) > 0.0:
				b.tri(ids[0], ids[2], ids[1])
				b.tri(ids[0], ids[3], ids[2])
			else:
				b.tri(ids[0], ids[1], ids[2])
				b.tri(ids[0], ids[2], ids[3])


## A locomotive: an express electric with a raked nose and a cab at the front, or a hood diesel with a cab, walkways and a long hood.
static func _loco(c: Ctx, electric: bool) -> void:
	var b := c.b
	var l := c.l
	var z0 := -l * 0.5
	var z1 := l * 0.5
	var fr := c.skirt
	b.uv = Vector2(0.0, 0.25)
	b.box(Vector3(0, 0.98, 0), Vector3(2.9, 0.42, l - 0.6), fr, true)
	b.uv = Vector2.ZERO
	if electric:
		var top := 3.70
		var sec := PackedVector2Array([Vector2(1.44, 1.10), Vector2(1.50, 1.32), Vector2(1.50, 2.05), Vector2(1.47, 2.85), Vector2(1.30, 3.42), Vector2(0.85, 3.64), Vector2(0.0, top)])
		var rows: Array = []
		var prof := [[z0 - 0.0, 0.58, 0.44], [z0 + 0.25, 0.80, 0.62], [z0 + 0.8, 0.93, 0.80], [z0 + 1.6, 0.985, 0.95], [z0 + 2.5, 1.0, 1.0], [z1 - 0.5, 1.0, 1.0], [z1, 0.96, 0.97]]
		for r: Array in prof:
			var row := PackedVector3Array()
			for j in sec.size():
				row.append(Vector3(-sec[j].x * float(r[1]), 1.10 + (sec[j].y - 1.10) * float(r[2]), r[0]))
			for j in range(sec.size() - 2, -1, -1):
				row.append(Vector3(sec[j].x * float(r[1]), 1.10 + (sec[j].y - 1.10) * float(r[2]), r[0]))
			rows.append(row)
		var ns := sec.size()
		_loft_paint(b, rows, func(i: int, j: int) -> Color:
			var k := j if j < ns - 1 else 2 * ns - 3 - j
			if i >= 1 and i <= 2 and k >= 2 and k <= 4:
				return PANE if c.q > 0 else Kit.c(Kit.GLASS, Color(0.3, 0.4, 0.5))          # side and front panes of the cab
			if k == 0 or k == 1:
				return c.second if k == 1 else c.skirt
			if k >= 4:
				return c.roof
			return c.body, c.g)
		_cab_room(c, Vector3(-1.12, F - 0.02, z0 + 0.85), Vector3(1.12, 3.05, z0 + 3.2), Vector3(0.5, F + 0.02, z0 + 2.55))
		_nose_cap(b, rows[0], c, Vector3(0, 0, -1))
		_nose_cap(b, rows[rows.size() - 1], c, Vector3(0, 0, 1))
		# the windscreen over the nose, two panes and a post
		for sx in [-1.0, 1.0]:
			b.box(Vector3(sx * 1.508, 1.62, 1.0), Vector3(0.02, 0.10, l - 5.0), c.line, true)
			for k in 5:                                                # ventilation grilles along the machine room
				var zc := -l * 0.5 + 5.6 + 2.2 * float(k)
				b.box(Vector3(sx * 1.49, 2.45, zc), Vector3(0.05, 0.70, 1.6), Kit.c(Kit.RUBBER, BLACK * 1.3), true)
				if c.q > 1:
					for s in 6:
						b.box(Vector3(sx * 1.52, 2.17 + 0.11 * float(s), zc), Vector3(0.03, 0.045, 1.56), Kit.c(Kit.STEEL, STEEL * 0.8), true)
			b.box(Vector3(sx * 1.50, 2.25, z0 + 3.7), Vector3(0.04, 2.0, 0.75), c.second, true)            # the crew door, rails
			for dz in [-0.48, 0.48]:
				b.box(Vector3(sx * 1.58, 2.1, z0 + 3.7 + dz), Vector3(0.035, 1.5, 0.035), Kit.c(Kit.STEEL, STEEL), true)
			for k in 3:
				b.box(Vector3(sx * 1.50, 0.45 + 0.27 * float(k), z0 + 3.7), Vector3(0.24, 0.04, 0.5), Kit.c(Kit.STEEL, STEEL), true)
			if c.q > 0:
				var rt := Vector3(0, 0, -sx)
				Txt.put(b, "E %d" % c.num, Vector3(sx * 1.525, 1.95, 1.0), rt, 0.34, Kit.c(Kit.STEEL, Color(0.8, 0.74, 0.55)))
				Txt.put(b, c.title, Vector3(sx * 1.518, 1.42, 1.5), rt, 0.20, Kit.c(Kit.PAINT, Color(0.12, 0.08, 0.06)))
		_head_lamps(c, z0 - 0.02, 1.62, 0.52, true)
		_head_lamps(c, z1 + 0.02, 1.62, 0.85, false)
		_pantograph(c, Vector3(0, top + 0.05, -2.2), true)
		_pantograph(c, Vector3(0, top + 0.05, 5.4), false)
		for k in 4:                                                     # roof boxes, insulators, the bus bar
			b.box(Vector3(0, top + 0.13, 0.4 + 1.15 * float(k)), Vector3(1.3, 0.26, 0.95), c.roof, false)
			b.cylinder(Vector3(0.5, top + 0.26, 0.4 + 1.15 * float(k)), 0.06, 0.22, 7, Kit.c(Kit.PAINT, Color(0.40, 0.16, 0.10)))
		b.box(Vector3(0.5, top + 0.50, 2.0), Vector3(0.04, 0.04, 7.0), Kit.c(Kit.STEEL, Color(0.6, 0.35, 0.2)), true)
	else:
		_hood_diesel(c)
	# snow plough, buffers, hoses, couplers
	for e in [-1.0, 1.0]:
		var ze: float = e * l * 0.5
		b.uv = Vector2(0.0, 0.3)
		b.box(Vector3(0, 0.90, ze + e * 0.02), Vector3(2.92, 0.46, 0.34), c.skirt, true)          # the buffer beam
		b.quad(Vector3(-1.45, 0.94, ze + e * 0.07), Vector3(1.45, 0.94, ze + e * 0.07), Vector3(1.25, 0.28, ze + e * 0.52), Vector3(-1.25, 0.28, ze + e * 0.52), Vector3(0, -0.4, -e * 0.9).normalized(), c.skirt)
		b.quad(Vector3(-1.45, 0.95, ze + e * 0.1), Vector3(1.45, 0.95, ze + e * 0.1), Vector3(1.25, 0.28, ze + e * 0.55), Vector3(-1.25, 0.28, ze + e * 0.55), Vector3(0, 0.4, e * 0.9).normalized(), Kit.c(Kit.PAINT, Color(0.72, 0.52, 0.06)))
		if c.q > 0:
			for k in 4:
				var x := -1.05 + 0.7 * float(k)
				b.quad(Vector3(x - 0.16, 0.96, ze + e * 0.11), Vector3(x + 0.10, 0.96, ze + e * 0.11), Vector3(x + 0.26, 0.28, ze + e * 0.565), Vector3(x, 0.28, ze + e * 0.565), Vector3(0, 0.4, e * 0.9).normalized(), Kit.c(Kit.PAINT, BLACK))
		b.uv = Vector2.ZERO
		_coupler(c, ze, e)
		if electric:
			for sx in [-1.0, 1.0]:
				b.box(Vector3(sx * 0.95, 1.08, ze + e * 0.16), Vector3(0.16, 0.16, 0.4), Kit.c(Kit.STEEL, STEEL * 0.7), true)
				var s2 := b.verts.size()
				b.cylinder(Vector3.ZERO, 0.24, 0.05, 12, Kit.c(Kit.STEEL, STEEL), -1.0, true, true)
				b.xform_from(s2, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * e), Vector3(sx * 0.95, 1.08, ze + e * 0.36)))


static func _nose_cap(b: MB, row: PackedVector3Array, c: Ctx, n: Vector3) -> void:
	var m := row.size()
	for j in m / 2:
		var a := row[j]
		var e := row[m - 1 - j]
		var a2 := row[j + 1]
		var e2 := row[m - 2 - j]
		b.quad(a, e, e2, a2, n, c.body if j > 0 else c.second)


static func _head_lamps(c: Ctx, z: float, y: float, x: float, front: bool) -> void:
	var b := c.b
	if c.q < 0:
		for sx in [-1.0, 1.0]:
			b.uv = Vector2(1.0, 0.0)
			b.box(Vector3(sx * x, y, z), Vector3(0.24, 0.24, 0.08), Kit.c(Kit.LAMP, Color(1.0, 0.95, 0.80) if front else Color(1.0, 0.05, 0.04)), true)
			b.uv = Vector2.ZERO
		return
	var n := -1.0 if z < 0.0 else 1.0
	for sx in [-1.0, 1.0]:
		var s := b.verts.size()
		b.cylinder(Vector3.ZERO, 0.17, 0.06, 12, Kit.c(Kit.STEEL, STEEL), -1.0, true)
		b.uv = Vector2(1.0, 0.0)
		b.cylinder(Vector3(0, 0.055, 0), 0.125, 0.02, 12, Kit.c(Kit.LAMP, Color(1.0, 0.95, 0.80) if front else Color(1.0, 0.05, 0.04)), -1.0, true)
		b.uv = Vector2.ZERO
		b.xform_from(s, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * n), Vector3(sx * x, y, z)))
		b.box(Vector3(sx * x, y - 0.30, z + n * 0.02), Vector3(0.18, 0.09, 0.05), Kit.c(Kit.LAMP, Color(1.0, 0.05, 0.04)), true)
	if front:
		b.uv = Vector2(1.0, 0.0)
		b.box(Vector3(0, y + 1.55, z + 0.9 if z < 0.0 else z), Vector3(0.44, 0.14, 0.10), Kit.c(Kit.LAMP, Color(1.0, 0.95, 0.80)), true)
		b.uv = Vector2.ZERO


static func _pantograph(c: Ctx, at: Vector3, up: bool) -> void:
	if c.q < 0 and not up:
		return
	var b := c.b
	var m := Kit.c(Kit.PAINT, Color(0.52, 0.08, 0.06))
	var st := Kit.c(Kit.STEEL, STEEL)
	for sx in [-0.55, 0.55]:
		b.box(at + Vector3(sx, 0.16, 0), Vector3(0.07, 0.07, 1.7), m, true)
		for sz in [-0.7, 0.7]:
			b.cylinder(at + Vector3(sx, 0.0, sz), 0.07, 0.16, 7, Kit.c(Kit.PAINT, Color(0.42, 0.18, 0.11)))
	var h := 2.25 if up else 0.35
	var knee := at + Vector3(0, 0.2 + h * 0.5, 1.25 if up else 1.5)
	var foot := at + Vector3(0, 0.2, -0.5)
	var head := at + Vector3(0, 0.2 + h, -0.15)
	for sx in [-0.42, 0.42]:
		b.strut(foot + Vector3(sx, 0, 0), knee + Vector3(sx * 0.6, 0, 0), 0.055, m, false)
		b.strut(knee + Vector3(sx * 0.6, 0, 0), head + Vector3(sx, 0, 0), 0.045, m, false)
	b.strut(knee + Vector3(-0.26, 0, 0), knee + Vector3(0.26, 0, 0), 0.05, m, false)
	b.strut(foot + Vector3(-0.42, 0, 0), foot + Vector3(0.42, 0, 0), 0.05, m, false)
	for dz in [-0.14, 0.14]:
		b.box(head + Vector3(0, 0.05, dz), Vector3(1.5, 0.05, 0.07), Kit.c(Kit.RUBBER, BLACK * 1.5), true)
		for sx in [-1.0, 1.0]:
			b.strut(head + Vector3(sx * 0.75, 0.05, dz), head + Vector3(sx * 1.0, -0.14, dz), 0.05, st, false)


static func _hood_diesel(c: Ctx) -> void:
	var b := c.b
	var l := c.l
	var z0 := -l * 0.5
	var hw := 1.08
	var gl := Kit.c(Kit.GLASS, Color(0.3, 0.4, 0.5))
	# low nose
	b.box(Vector3(0, 1.78, z0 + 0.95), Vector3(2.0, 1.2, 1.6), c.body, false)
	b.quad(Vector3(-1.0, 2.38, z0 + 0.15), Vector3(1.0, 2.38, z0 + 0.15), Vector3(1.0, 2.62, z0 + 1.7), Vector3(-1.0, 2.62, z0 + 1.7), Vector3(0, 0.98, -0.16), c.body)
	for k in (5 if c.q > 0 else 0):                                     # warning stripes on the nose
		var x := -0.95 + 0.42 * float(k)
		b.quad(Vector3(x, 1.22, z0 + 0.14), Vector3(x + 0.20, 1.22, z0 + 0.14), Vector3(x + 0.38, 1.62, z0 + 0.14), Vector3(x + 0.18, 1.62, z0 + 0.14), Vector3(0, 0, -1), Kit.c(Kit.PAINT, Color(0.80, 0.60, 0.06)))
	# the cab: walls, four panes in front, side windows with frames, a roof with an overhang
	var zc := z0 + 3.0
	b.box(Vector3(0, 1.85, zc), Vector3(2.9, 1.3, 2.6), c.body, false)
	for sx in [-1.0, 1.0]:
		for zz in [zc - 1.24, zc + 0.05, zc + 1.24]:
			b.box(Vector3(sx * 1.40, 2.92, zz), Vector3(0.10, 0.9, 0.12), c.body, false)
		b.box(Vector3(sx * 1.40, 2.92, zc), Vector3(0.03, 0.84, 2.4), gl, false)
		b.box(Vector3(sx * 1.46, 2.50, zc), Vector3(0.12, 0.05, 2.5), Kit.c(Kit.RUBBER, BLACK), true)
		b.box(Vector3(sx * 1.455, 1.90, zc), Vector3(0.02, 0.16, 2.6), c.line, true)
	for x in [-1.38, -0.5, 0.5, 1.38]:
		b.box(Vector3(x, 2.92, zc - 1.28), Vector3(0.10, 0.9, 0.09), c.body, false)
	b.quad(Vector3(-1.34, 2.50, zc - 1.27), Vector3(1.34, 2.50, zc - 1.27), Vector3(1.34, 3.36, zc - 1.27), Vector3(-1.34, 3.36, zc - 1.27), Vector3(0, 0, -1), gl)
	b.quad(Vector3(-1.34, 2.50, zc + 1.27), Vector3(1.34, 2.50, zc + 1.27), Vector3(1.34, 3.36, zc + 1.27), Vector3(-1.34, 3.36, zc + 1.27), Vector3(0, 0, 1), c.body)
	for sx in [-1.0, 1.0]:                                          # the roof of the cab: two slopes
		b.quad(Vector3(sx * 1.55, 3.34, zc - 1.5), Vector3(sx * 1.55, 3.34, zc + 1.45), Vector3(0, 3.70, zc + 1.45), Vector3(0, 3.70, zc - 1.5), Vector3(sx * 0.23, 0.97, 0), c.roof)
	b.quad(Vector3(-1.55, 3.34, zc - 1.5), Vector3(1.55, 3.34, zc - 1.5), Vector3(0, 3.70, zc - 1.5), Vector3(0, 3.70, zc - 1.5), Vector3(0, 0, -1), c.body)
	b.quad(Vector3(-1.55, 3.34, zc + 1.45), Vector3(1.55, 3.34, zc + 1.45), Vector3(0, 3.70, zc + 1.45), Vector3(0, 3.70, zc + 1.45), Vector3(0, 0, 1), c.body)
	b.uv = Vector2(1.0, 0.0)
	for sx in [-0.16, 0.16]:
		b.box(Vector3(sx, 3.48, zc - 1.53), Vector3(0.20, 0.18, 0.08), Kit.c(Kit.LAMP, Color(1.0, 0.95, 0.8)), true)
	b.uv = Vector2.ZERO
	_head_lamps(c, z0 + 0.13, 1.95, 0.72, true)
	_head_lamps(c, l * 0.5 - 0.35, 2.0, 0.7, false)
	# the long hood: doors, louvres, radiator, fans, exhaust
	var h0 := zc + 1.3
	var h1 := l * 0.5 - 0.35
	var hm := (h0 + h1) * 0.5
	var hl := h1 - h0
	b.box(Vector3(0, 2.20, hm), Vector3(hw * 2.0, 2.05, hl), c.body, false)
	for sx in [-1.0, 1.0]:
		b.quad(Vector3(sx * hw, 3.22, h0), Vector3(sx * hw, 3.22, h1), Vector3(sx * 0.72, 3.48, h1), Vector3(sx * 0.72, 3.48, h0), Vector3(sx * 0.6, 0.8, 0), c.body)
		b.box(Vector3(sx * (hw + 0.005), 1.50, hm), Vector3(0.02, 0.34, hl), c.second, true)
		b.box(Vector3(sx * (hw + 0.012), 1.76, hm), Vector3(0.02, 0.07, hl), c.line, true)
		var nd := int(hl / 0.92) if c.q >= 0 else 0
		for k in nd:
			var z := h0 + 0.5 + 0.92 * float(k)
			b.box(Vector3(sx * (hw + 0.015), 2.45, z), Vector3(0.03, 1.15, 0.84), c.body, true)
			if c.q > 1:
				b.box(Vector3(sx * (hw + 0.045), 2.45, z + 0.32), Vector3(0.03, 0.16, 0.04), Kit.c(Kit.STEEL, STEEL), true)
				for s in (5 if k % 3 != 1 else 0):
					b.box(Vector3(sx * (hw + 0.035), 2.55 + 0.085 * float(s), z), Vector3(0.02, 0.035, 0.62), Kit.c(Kit.RUBBER, BLACK), true)
		if c.q > 0:
			Txt.put(b, c.title, Vector3(sx * (hw + 0.022), 1.50, hm - 0.5), Vector3(0, 0, -sx), 0.24, Kit.c(Kit.PAINT, Color(0.92, 0.90, 0.84) if c.kind == &"ore" else Color(0.08, 0.14, 0.12)))
			Txt.put(b, str(c.num), Vector3(sx * 1.465, 2.18, zc), Vector3(0, 0, -sx), 0.30, Kit.c(Kit.PAINT, Color(0.94, 0.92, 0.84)))
		# walkway and handrail
		b.box(Vector3(sx * 1.28, 1.20, hm), Vector3(0.42, 0.05, hl), Kit.c(Kit.STEEL, STEEL * 0.6), true)
		var np := int(hl / (1.5 if c.q >= 0 else 5.0))
		for k in np + 1:
			b.box(Vector3(sx * 1.45, 1.72, h0 + hl * float(k) / float(np)), Vector3(0.035, 1.0, 0.035), Kit.c(Kit.PAINT, Color(0.85, 0.66, 0.08)), true)
		for y in [1.72, 2.22]:
			b.box(Vector3(sx * 1.45, y, hm), Vector3(0.03, 0.03, hl), Kit.c(Kit.PAINT, Color(0.85, 0.66, 0.08)), true)
	b.quad(Vector3(-0.72, 3.48, h0), Vector3(0.72, 3.48, h0), Vector3(0.72, 3.48, h1), Vector3(-0.72, 3.48, h1), Vector3.UP, c.roof)
	b.quad(Vector3(-hw, 1.18, h1), Vector3(hw, 1.18, h1), Vector3(hw, 3.22, h1), Vector3(-hw, 3.22, h1), Vector3(0, 0, 1), c.body)
	b.quad(Vector3(-hw, 3.22, h1), Vector3(hw, 3.22, h1), Vector3(0.72, 3.48, h1), Vector3(-0.72, 3.48, h1), Vector3(0, 0, 1), c.body)
	for k in 2:
		var zf := h1 - 1.1 - 1.3 * float(k)
		b.cylinder(Vector3(0, 3.48, zf), 0.56, 0.13, 14, Kit.c(Kit.STEEL, STEEL * 0.7), 0.52, false)
		b.cylinder(Vector3(0, 3.59, zf), 0.52, 0.01, 14, Kit.c(Kit.RUBBER, BLACK), -1.0, true)
		if c.q > 0:
			for a in 5:
				var s := b.verts.size()
				b.box(Vector3.ZERO, Vector3(1.0, 0.015, 0.05), Kit.c(Kit.STEEL, STEEL * 0.8), true)
				b.xform_from(s, Transform3D(Basis(Vector3.UP, PI * 0.2 * float(a)), Vector3(0, 3.61, zf)))
	b.box(Vector3(0, 3.66, h0 + 3.2), Vector3(0.34, 0.36, 0.9), Kit.c(Kit.RUBBER, BLACK * 1.4), true)
	b.box(Vector3(0.45, 3.56, h0 + 1.2), Vector3(0.14, 0.14, 0.6), Kit.c(Kit.PAINT, Color(0.75, 0.55, 0.10)), true)          # the horns
	b.box(Vector3(0, 0.62, 0.8), Vector3(2.5, 0.72, 4.4), Kit.c(Kit.PAINT, DARK), true)                                      # the fuel tank
	_desk(c, Vector3(0.55, F + 0.05, zc - 0.55))


const PANE := Color(-1, 0, 0, 0)


## The inside of a cab: walls, floor and ceiling seen from within, a door and lockers at the back, the desk, the chair, a lamp.
static func _cab_room(c: Ctx, a: Vector3, e: Vector3, seat: Vector3) -> void:
	if c.q < 1:
		return
	var b := c.b
	var first := b.verts.size()
	var w := Kit.c(Kit.PAINT, Color(0.46, 0.50, 0.48))
	b.quad(Vector3(a.x, a.y, a.z), Vector3(e.x, a.y, a.z), Vector3(e.x, a.y, e.z), Vector3(a.x, a.y, e.z), Vector3.UP, Kit.c(Kit.RUBBER, Color(0.16, 0.17, 0.18)))
	b.quad(Vector3(a.x, e.y, a.z + 1.2), Vector3(e.x, e.y, a.z + 1.2), Vector3(e.x, e.y, e.z), Vector3(a.x, e.y, e.z), Vector3.DOWN, w)
	b.quad(Vector3(a.x, a.y, e.z), Vector3(e.x, a.y, e.z), Vector3(e.x, e.y, e.z), Vector3(a.x, e.y, e.z), Vector3.FORWARD, w)
	for s in [a.x, e.x]:
		b.quad(Vector3(s, a.y, a.z), Vector3(s, a.y, e.z), Vector3(s, a.y + 0.95, e.z), Vector3(s, a.y + 0.95, a.z), Vector3(1.0 if s == a.x else -1.0, 0, 0), w)
	b.box(Vector3(-0.5, a.y + 1.0, e.z - 0.04), Vector3(0.8, 2.0, 0.05), Kit.c(Kit.PAINT, Color(0.30, 0.33, 0.35)), true)
	b.box(Vector3(0.55, a.y + 1.25, e.z - 0.12), Vector3(0.8, 1.5, 0.22), Kit.c(Kit.PAINT, Color(0.52, 0.52, 0.46)), true)
	b.uv = Vector2(0.45, 0.0)
	b.box(Vector3(0, e.y - 0.05, e.z - 0.7), Vector3(0.8, 0.05, 0.2), Kit.c(Kit.LAMP, Color(1.0, 0.9, 0.72)), true)
	b.uv = Vector2.ZERO
	_desk(c, seat)
	_room_light(b, first, 0.22)


## The driver's desk, chair and the driver, behind the cab glass of a hood diesel (and of the electric, TrainCab uses the same).
static func _desk(c: Ctx, at: Vector3) -> void:
	if c.q < 1:
		return
	var b := c.b
	b.box(at + Vector3(0, 0.95, -0.72), Vector3(1.3, 0.10, 0.5), Kit.c(Kit.PAINT, Color(0.22, 0.24, 0.26)), true)
	b.box(at + Vector3(0, 0.50, -0.85), Vector3(1.3, 0.9, 0.32), Kit.c(Kit.PAINT, Color(0.30, 0.32, 0.34)), false)
	for k in 3:
		b.uv = Vector2(float(k) * 0.3 + 0.1, 0.0)
		b.box(at + Vector3(-0.42 + 0.42 * float(k), 1.16, -0.88), Vector3(0.34, 0.26, 0.04), Kit.c(Kit.SCREEN, [Color(0.2, 0.9, 0.5), Color(0.2, 0.7, 1.0), Color(1.0, 0.6, 0.1)][k]), true)
	b.uv = Vector2.ZERO
	b.box(at + Vector3(0, 0.43, 0.02), Vector3(0.48, 0.09, 0.48), c.seat, true)
	b.box(at + Vector3(0, 0.84, 0.27), Vector3(0.46, 0.74, 0.09), c.seat, true)
	b.cylinder(at, 0.05, 0.40, 7, Kit.c(Kit.STEEL, STEEL), -1.0, false)
	b.strut(at + Vector3(-0.35, 1.0, -0.62), at + Vector3(-0.35, 1.22, -0.54), 0.04, Kit.c(Kit.PAINT, Color(0.7, 0.1, 0.08)), true)
	b.strut(at + Vector3(0.35, 1.0, -0.62), at + Vector3(0.35, 1.2, -0.70), 0.04, Kit.c(Kit.PAINT, BLACK), true)


static func _coupler(c: Ctx, ze: float, e: float) -> void:
	var b := c.b
	var m := Kit.c(Kit.STEEL, STEEL * 0.55)
	b.box(Vector3(0, 0.88, ze + e * 0.25), Vector3(0.24, 0.24, 0.6), m, true)
	if c.q >= 0:
		b.box(Vector3(0.05, 0.88, ze + e * 0.55), Vector3(0.36, 0.32, 0.18), m, true)
		for sx in [-0.5, 0.5]:
			Kit.tube(b, PackedVector3Array([Vector3(sx, 0.95, ze), Vector3(sx, 0.62, ze + e * 0.22), Vector3(sx * 0.9, 0.70, ze + e * 0.45)]), 0.03, Kit.c(Kit.RUBBER, BLACK), 5)


# --- under the floor ------------------------------------------------------------------------------------------------------------------

static func _hover(c: Ctx) -> void:
	var b := c.b
	var l := c.l
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 1.22, 0.42, 0.0), Vector3(0.46, 0.50, l - 7.2), c.skirt, true)
		b.uv = Vector2(0.3, 0.0)
		b.box(Vector3(sx * 1.24, 0.16, 0.0), Vector3(0.22, 0.05, l - 7.6), Kit.c(Kit.LAMP, Color(0.20, 0.75, 1.0)), true)
		b.uv = Vector2.ZERO
		if c.q > 1:
			var n := int((l - 8.0) / 1.6)
			for k in n:
				b.box(Vector3(sx * 1.46, 0.45, -l * 0.5 + 4.4 + 1.6 * float(k)), Vector3(0.05, 0.34, 1.1), Kit.c(Kit.STEEL, STEEL * 0.7), true)
	b.box(Vector3(0, 0.75, 0), Vector3(2.2, 0.5, l - 6.0), Kit.c(Kit.PAINT, DARK), true)


static func _bogies(c: Ctx, type: StringName) -> void:
	var b := c.b
	var l := c.l
	var fr := Kit.c(Kit.PAINT, DARK * 1.5)
	var st := Kit.c(Kit.STEEL, STEEL * 0.8)
	b.uv = Vector2(0.0, 0.55)
	for e in [-1.0, 1.0]:
		var z: float = e * (l * 0.5 - 3.2)
		if c.q < 0:
			b.box(Vector3(0, 0.55, z), Vector3(2.1, 0.7, 3.2), fr, true)
			continue
		b.box(Vector3(0, 0.66, z), Vector3(1.9, 0.22, 0.6), fr, true)
		for sx in [-1.0, 1.0]:
			# the side frame dips between the wheels, axle boxes with covers, coil springs, a damper
			var x: float = sx * 1.02
			b.box(Vector3(x, 0.60, z), Vector3(0.16, 0.24, 1.3), fr, true)
			for w in [-1.0, 1.0]:
				b.strut(Vector3(x, 0.62, z + w * 0.6), Vector3(x, 0.80, z + w * 1.05), 0.18, fr, false)
				b.box(Vector3(x, 0.80, z + w * 1.30), Vector3(0.16, 0.16, 0.6), fr, true)
				var s := b.verts.size()
				b.cylinder(Vector3.ZERO, 0.19, 0.20, 10 if c.q > 0 else 7, st, 0.15, true)
				b.xform_from(s, Transform3D(Basis(Vector3.FORWARD, PI * 0.5 * sx), Vector3(x + sx * 0.02, 0.46, z + w * 1.15)))
				if c.q > 1:
					for d in [-0.22, 0.22]:
						b.cylinder(Vector3(x, 0.56, z + w * 1.15 + d), 0.075, 0.20, 7, st, -1.0, false)
			if c.q > 1:
				b.cylinder(Vector3(x, 0.70, z - 0.16), 0.12, 0.34, 9, st, -1.0, false)
				b.cylinder(Vector3(x, 0.70, z + 0.16), 0.12, 0.34, 9, st, -1.0, false)
				b.strut(Vector3(x + sx * 0.10, 0.55, z + 0.5), Vector3(x + sx * 0.10, 1.0, z - 0.45), 0.07, Kit.c(Kit.PAINT, Color(0.70, 0.50, 0.08)), false)
			for w in [-1.15, 1.15]:                                 # wheel: tread, flange, a dished web
				var s3 := b.verts.size()
				var seg := 18 if c.q > 0 else 10
				b.cylinder(Vector3(0, -0.07, 0), 0.46, 0.14, seg, Kit.c(Kit.STEEL, STEEL), 0.45, false)
				b.cylinder(Vector3(0, 0.05, 0), 0.40, 0.02, seg, Kit.c(Kit.PAINT, Color(0.16, 0.13, 0.11)), 0.16, true)
				b.cylinder(Vector3(0, -0.10, 0), 0.49, 0.03, seg, Kit.c(Kit.STEEL, STEEL), -1.0, true, true)
				b.xform_from(s3, Transform3D(Basis(Vector3.FORWARD, PI * 0.5 * sx), Vector3(sx * 0.76, 0.46, z + w)))
				if c.q > 1:
					b.box(Vector3(sx * 0.76, 0.50, z + w + (0.50 if w < 0.0 else -0.50)), Vector3(0.10, 0.28, 0.07), Kit.c(Kit.RUBBER, BLACK * 1.6), true)
		for w in [-1.15, 1.15]:
			b.box(Vector3(0, 0.46, z + w), Vector3(1.5, 0.13, 0.13), st, true)
	if type == &"loco_diesel" or type == &"loco_electric":
		b.uv = Vector2.ZERO
		if type == &"loco_electric" and c.q > 0:
			b.box(Vector3(0, 0.58, 0), Vector3(2.3, 0.66, 4.0), fr, true)
		return
	# the underframe: a sill, boxes with lids, air tanks, pipes
	if c.q >= 0:
		b.box(Vector3(0, 0.88, 0), Vector3(0.5, 0.26, l - 2.4), fr, true)
		if type == &"coach":
			var lay := [[-2.6, 1.7, 0.95], [-0.5, 1.3, 1.05], [1.6, 1.8, 0.90], [3.6, 1.0, 1.0]]
			for k in lay.size():
				var bx: Array = lay[k]
				for sx in [-1.0, 1.0]:
					b.box(Vector3(sx * 0.95, 0.55, float(bx[0])), Vector3(0.9, 0.58, float(bx[1])), Kit.c(Kit.PAINT, Color(0.20, 0.21, 0.22) if k % 2 == 0 else Color(0.14, 0.15, 0.16)), true)
					if c.q > 1:
						b.box(Vector3(sx * 1.41, 0.55, float(bx[0])), Vector3(0.03, 0.44, float(bx[1]) - 0.14), Kit.c(Kit.PAINT, Color(0.26, 0.27, 0.28)), true)
			for sx in [-1.0, 1.0]:
				var s4 := b.verts.size()
				b.cylinder(Vector3.ZERO, 0.24, 1.6, 10, Kit.c(Kit.PAINT, Color(0.24, 0.25, 0.26)), -1.0, true, true)
				b.xform_from(s4, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 0.9, 0.58, -5.2)))
		elif c.q > 0:
			for sx in [-1.0, 1.0]:
				b.strut(Vector3(sx * 1.25, 0.95, -l * 0.5 + 4.6), Vector3(sx * 1.25, 0.55, -1.0), 0.07, fr, false)
				b.strut(Vector3(sx * 1.25, 0.95, l * 0.5 - 4.6), Vector3(sx * 1.25, 0.55, 1.0), 0.07, fr, false)
				b.box(Vector3(sx * 1.25, 0.55, 0), Vector3(0.07, 0.07, 2.0), fr, true)
		for e in [-1.0, 1.0]:
			_coupler(c, e * l * 0.5, e)
	b.uv = Vector2.ZERO


# --- freight -----------------------------------------------------------------------------------------------------------------------------

static func _deck(c: Ctx) -> void:
	c.b.uv = Vector2(0.0, 0.3)
	c.b.box(Vector3(0, F - 0.12, 0), Vector3(2.96, 0.24, c.l), Kit.c(Kit.PAINT, DARK * 1.4), true)
	for sx in [-1.0, 1.0]:
		c.b.box(Vector3(sx * 1.46, F - 0.16, 0), Vector3(0.08, 0.34, c.l), Kit.c(Kit.PAINT, DARK * 1.8), true)
	c.b.uv = Vector2.ZERO


static func _end_ladder(c: Ctx, x: float, z: float, y1: float) -> void:
	if c.q < 0:
		return
	var st := Kit.c(Kit.PAINT, Color(0.80, 0.62, 0.08))
	for d in [-0.2, 0.2]:
		c.b.box(Vector3(x, (0.7 + y1) * 0.5, z + d), Vector3(0.035, y1 - 0.7, 0.035), st, true)
	var y := 0.8
	while y < y1:
		c.b.box(Vector3(x, y, z), Vector3(0.03, 0.03, 0.4), st, true)
		y += 0.34


static func _boxcar(c: Ctx) -> void:
	var b := c.b
	var l := c.l
	_deck(c)
	var top := 3.95
	var h := top - F
	var cm := Kit.c(Kit.PAINT, Color(0.42, 0.14, 0.07))
	var hz := l * 0.5 - 0.15
	b.uv = Vector2(0.0, 0.12)
	b.box(Vector3(0, F + h * 0.5, 0), Vector3(2.80, h, l - 0.3), cm, false)
	for sx in [-1.0, 1.0]:
		var n := int((l - 4.4) / 0.9 / 2.0)
		for e in [-1.0, 1.0]:
			for k in n + 1:                                         # posts of the side wall
				b.box(Vector3(sx * 1.43, F + h * 0.5, e * (2.1 + (hz - 2.15) * float(k) / float(n))), Vector3(0.09, h - 0.1, 0.10), cm, true)
		# the sliding door with ribs, rails, a bar
		var dc := Kit.c(Kit.PAINT, Color(0.33, 0.11, 0.06))
		b.box(Vector3(sx * 1.45, F + h * 0.5 - 0.02, 0), Vector3(0.08, h - 0.3, 3.5), dc, true)
		for k in (7 if c.q > 0 else 0):
			b.box(Vector3(sx * 1.50, F + 0.35 + (h - 0.8) * float(k) / 6.0, 0), Vector3(0.05, 0.10, 3.3), dc, true)
		for y in [F + 0.10, top - 0.12]:
			b.box(Vector3(sx * 1.50, y, 0.8), Vector3(0.08, 0.09, 5.4), Kit.c(Kit.STEEL, STEEL * 0.7), true)
		b.box(Vector3(sx * 1.54, 2.1, 1.5), Vector3(0.05, 1.2, 0.07), Kit.c(Kit.STEEL, STEEL), true)
		if c.q > 0:
			var rt := Vector3(0, 0, -sx)
			var wh := Kit.c(Kit.PAINT, Color(0.80, 0.78, 0.72))
			Txt.put(b, "IR %d" % c.num, Vector3(sx * 1.41, 3.0, -sx * 4.3), rt, 0.34, wh)
			Txt.put(b, "LOAD 64 T", Vector3(sx * 1.41, 2.5, -sx * 4.3), rt, 0.15, wh)
			Txt.put(b, "IRON", Vector3(sx * 1.41, 3.0, sx * 4.3), rt, 0.46, wh)
			Txt.put(b, "RANGE", Vector3(sx * 1.41, 2.4, sx * 4.3), rt, 0.46, wh)
	for e in [-1.0, 1.0]:                                          # pressed ends
		for k in 5:
			b.box(Vector3(0, F + 0.35 + 0.5 * float(k), e * (hz + 0.03)), Vector3(2.6, 0.16, 0.08), cm, true)
	b.uv = Vector2.ZERO
	for sx in [-1.0, 1.0]:                                          # a shallow roof with seams and a running board
		b.quad(Vector3(sx * 1.48, top - 0.02, -hz - 0.08), Vector3(sx * 1.48, top - 0.02, hz + 0.08), Vector3(0, top + 0.20, hz + 0.08), Vector3(0, top + 0.20, -hz - 0.08), Vector3(sx * 0.14, 0.99, 0), Kit.c(Kit.PAINT, Color(0.40, 0.41, 0.42)))
		for k in 9:
			var z := -hz + 2.0 * hz * float(k) / 8.0
			b.strut(Vector3(sx * 1.48, top, z), Vector3(0, top + 0.21, z), 0.05, Kit.c(Kit.PAINT, Color(0.44, 0.45, 0.46)), false)
	for e in [-1.0, 1.0]:
		b.quad(Vector3(-1.48, top - 0.02, e * (hz + 0.08)), Vector3(1.48, top - 0.02, e * (hz + 0.08)), Vector3(0, top + 0.20, e * (hz + 0.08)), Vector3(0, top + 0.20, e * (hz + 0.08)), Vector3(0, 0, e), cm)
	_end_ladder(c, 1.52, hz - 0.3, 3.9)
	_end_ladder(c, -1.52, -hz + 0.3, 3.9)


static func _tankcar(c: Ctx) -> void:
	var b := c.b
	var l := c.l
	_deck(c)
	var tl := l - 1.6
	var col := Kit.c(Kit.COACH, Color(0.07, 0.075, 0.08))
	var s := b.verts.size()
	var seg := 22 if c.q > 0 else 12
	b.cylinder(Vector3(0, -tl * 0.5, 0), 1.36, tl, seg, col, -1.0, false)
	for e in [-1.0, 1.0]:                                          # dished ends
		var rows: Array = []
		for k in 4:
			var a := PI * 0.5 * float(k) / 3.0
			var r := PackedVector3Array()
			for j in seg + 1:
				var t := TAU * float(j) / float(seg)
				r.append(Vector3(cos(t) * 1.36 * cos(a), e * (tl * 0.5 + sin(a) * 0.42), sin(t) * 1.36 * cos(a)))
			rows.append(r)
		for i in 3:
			for j in seg:
				var m := ((rows[i][j] as Vector3) + (rows[i + 1][j + 1] as Vector3)) * 0.5
				var nn := Vector3(m.x, (m.y - e * tl * 0.5) * 4.0, m.z).normalized()
				b.quad(rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], nn, col)
	b.xform_from(s, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.58, 0)))
	for k in 5:                                                    # bands
		var z := -tl * 0.5 + 0.6 + (tl - 1.2) * float(k) / 4.0
		var s2 := b.verts.size()
		b.cylinder(Vector3(0, -0.05, 0), 1.385, 0.10, seg, Kit.c(Kit.STEEL, STEEL * 0.7), -1.0, false)
		b.xform_from(s2, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.58, z)))
	b.cylinder(Vector3(0, 3.86, 0), 0.52, 0.30, 14, col, 0.48)
	b.cylinder(Vector3(0, 4.15, 0), 0.30, 0.10, 12, Kit.c(Kit.STEEL, STEEL))
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.62, 3.98, 0), Vector3(0.44, 0.04, 3.4), Kit.c(Kit.STEEL, STEEL * 0.6), true)
		for z in [-1.65, 0.0, 1.65]:
			b.box(Vector3(sx * 0.84, 4.35, z), Vector3(0.035, 0.75, 0.035), Kit.c(Kit.PAINT, Color(0.80, 0.62, 0.08)), true)
		b.box(Vector3(sx * 0.84, 4.72, 0), Vector3(0.03, 0.03, 3.3), Kit.c(Kit.PAINT, Color(0.80, 0.62, 0.08)), true)
		for z in [-l * 0.5 + 1.7, l * 0.5 - 1.7]:
			b.box(Vector3(sx * 0.95, 1.50, z), Vector3(0.5, 0.75, 0.55), Kit.c(Kit.PAINT, DARK * 1.5), true)
		if c.q > 0:
			var rt := Vector3(0, 0, -sx)
			Txt.put(b, "TX %d" % c.num, Vector3(sx * 1.372, 2.75, -sx * 3.2), rt, 0.34, Kit.c(Kit.PAINT, Color(0.85, 0.83, 0.78)))
			Txt.put(b, "FLAMMABLE", Vector3(sx * 1.372, 2.72, sx * 3.0), rt, 0.24, Kit.c(Kit.PAINT, Color(0.85, 0.30, 0.05)))
			var s5 := b.verts.size()                          # a warning diamond
			b.box(Vector3.ZERO, Vector3(0.03, 0.44, 0.44), Kit.c(Kit.PAINT, Color(0.80, 0.16, 0.06)), true)
			b.xform_from(s5, Transform3D(Basis(Vector3.RIGHT, PI * 0.25), Vector3(sx * 1.37, 2.6, 0)))
	_end_ladder(c, 1.40, 0.9, 3.9)
	_end_ladder(c, -1.40, -0.9, 3.9)


static func _hopper(c: Ctx) -> void:
	var b := c.b
	var l := c.l
	_deck(c)
	var hz := l * 0.5 - 0.15
	var col := Kit.c(Kit.PAINT, Color(0.30, 0.20, 0.15))
	var ytop := 4.05
	b.uv = Vector2(0.0, 0.18)
	for sx in [-1.0, 1.0]:
		b.quad(Vector3(sx * 1.40, 2.0, -hz), Vector3(sx * 1.40, 2.0, hz), Vector3(sx * 1.40, ytop, hz), Vector3(sx * 1.40, ytop, -hz), Vector3(sx, 0, 0), col)
		b.quad(Vector3(sx * 1.40, 2.0, -hz + 1.4), Vector3(sx * 1.40, 2.0, hz - 1.4), Vector3(sx * 0.95, 1.18, hz - 2.2), Vector3(sx * 0.95, 1.18, -hz + 2.2), Vector3(sx * 0.87, -0.48, 0), col)
		b.quad(Vector3(sx * 1.28, 3.7, -hz + 0.1), Vector3(sx * 1.28, 3.7, hz - 0.1), Vector3(sx * 1.30, ytop, hz - 0.1), Vector3(sx * 1.30, ytop, -hz + 0.1), Vector3(-sx, 0, 0), col)
		b.box(Vector3(sx * 1.38, ytop, 0), Vector3(0.20, 0.12, hz * 2.0 + 0.1), col, true)
		var n := 8
		for k in n + 1:
			b.box(Vector3(sx * 1.45, 3.0, -hz + 2.0 * hz * float(k) / float(n)), Vector3(0.11, 2.05, 0.12), col, true)
		if c.q > 0:
			Txt.put(b, "ORE %d" % c.num, Vector3(sx * 1.415, 2.5, -sx * 3.55), Vector3(0, 0, -sx), 0.26, Kit.c(Kit.PAINT, Color(0.80, 0.78, 0.70)))
	for e in [-1.0, 1.0]:
		b.quad(Vector3(-1.40, 2.0, e * hz), Vector3(1.40, 2.0, e * hz), Vector3(1.40, ytop, e * hz), Vector3(-1.40, ytop, e * hz), Vector3(0, 0, e), col)
		b.quad(Vector3(-1.40, 2.0, e * hz), Vector3(1.40, 2.0, e * hz), Vector3(1.30, 1.18, e * (hz - 1.9)), Vector3(-1.30, 1.18, e * (hz - 1.9)), Vector3(0, -0.8, e * 0.5), col)
		b.box(Vector3(0, ytop, e * hz), Vector3(2.9, 0.12, 0.18), col, true)
		for k in 3:
			b.box(Vector3(0, 2.4 + 0.5 * float(k), e * (hz + 0.05)), Vector3(2.7, 0.12, 0.10), col, true)
	b.uv = Vector2.ZERO
	# the ore: a rough heap
	var oc := Kit.c(Arch_RUSTIC, Color(0.34, 0.20, 0.13))
	var nx := 6 if c.q > 0 else 4
	var nz := 16 if c.q > 0 else 8
	var hgt := func(i: int, j: int) -> float:
		var fx := 1.0 - pow(absf(float(i) / float(nx) * 2.0 - 1.0), 2.0)
		var fz := 0.75 + 0.25 * sin(float(j) / float(nz) * PI * 4.0)
		var h := fposmod(sin(float(i * 12 + j * 78) + float(c.num)) * 43758.5, 1.0)
		return 3.72 + 0.62 * fx * fz + 0.14 * h
	for i in nx:
		for j in nz:
			var p := func(a: int, e2: int) -> Vector3: return Vector3(-1.28 + 2.56 * float(a) / float(nx), hgt.call(a, e2), -hz + 0.1 + (2.0 * hz - 0.2) * float(e2) / float(nz))
			var p0: Vector3 = p.call(i, j)
			var p1: Vector3 = p.call(i + 1, j)
			var p2: Vector3 = p.call(i + 1, j + 1)
			var p3: Vector3 = p.call(i, j + 1)
			var nn := (p3 - p0).cross(p1 - p0).normalized()
			b.quad(p0, p1, p2, p3, nn if nn.y > 0.0 else -nn, oc)
	_end_ladder(c, 1.52, hz - 0.35, 4.0)
	_end_ladder(c, -1.52, -hz + 0.35, 4.0)


const Arch_RUSTIC := 9


static func _flatcar(c: Ctx, idx: int) -> void:
	var b := c.b
	var l := c.l
	_deck(c)
	var pal: Array = [[Color(0.55, 0.10, 0.07), "HARAN"], [Color(0.07, 0.20, 0.42), "BLUE STAR"], [Color(0.74, 0.46, 0.06), "TERRA"], [Color(0.07, 0.32, 0.20), "EVERLINE"], [Color(0.62, 0.62, 0.58), "NORDSEA"], [Color(0.26, 0.10, 0.34), "VAEL CARGO"]]
	var p: Array = pal[(idx * 5 + 2) % pal.size()]
	var col := Kit.c(Kit.PAINT, p[0])
	var y0 := F + 0.06
	var h := 2.55
	var hl := 6.1
	# one long box or two short ones
	var parts: Array = [[0.0, hl]] if idx % 2 == 0 else [[-3.06, 3.0], [3.06, 3.0]]
	for k in parts.size():
		var zc: float = parts[k][0]
		var hz: float = parts[k][1]
		var cc := col if k == 0 else Kit.c(Kit.PAINT, pal[(idx * 5 + 4) % pal.size()][0])
		b.uv = Vector2(0.0, 0.10)
		b.quad(Vector3(-1.20, y0 + h, zc - hz), Vector3(1.20, y0 + h, zc - hz), Vector3(1.20, y0 + h, zc + hz), Vector3(-1.20, y0 + h, zc + hz), Vector3.UP, cc)
		for sx in [-1.0, 1.0]:                                  # corrugated sides: real folds
			var n := int(hz * 2.0 / (0.28 if c.q > 0 else 0.7))
			var dz := (hz * 2.0 - 0.3) / float(n)
			for j in n:
				var za := zc - hz + 0.15 + dz * float(j)
				var xi: float = sx * 1.17
				var xo: float = sx * 1.215
				var w1 := dz * 0.34
				var w2 := dz * 0.16
				b.quad(Vector3(xi, y0, za), Vector3(xi, y0, za + w1), Vector3(xi, y0 + h, za + w1), Vector3(xi, y0 + h, za), Vector3(sx, 0, 0), cc)
				b.quad(Vector3(xi, y0, za + w1), Vector3(xo, y0, za + w1 + w2), Vector3(xo, y0 + h, za + w1 + w2), Vector3(xi, y0 + h, za + w1), Vector3(sx * 0.7, 0, -0.7), cc)
				b.quad(Vector3(xo, y0, za + w1 + w2), Vector3(xo, y0, za + dz - w2), Vector3(xo, y0 + h, za + dz - w2), Vector3(xo, y0 + h, za + w1 + w2), Vector3(sx, 0, 0), cc)
				b.quad(Vector3(xo, y0, za + dz - w2), Vector3(xi, y0, za + dz), Vector3(xi, y0 + h, za + dz), Vector3(xo, y0 + h, za + dz - w2), Vector3(sx * 0.7, 0, 0.7), cc)
			for y in [y0 + 0.07, y0 + h - 0.07]:
				b.box(Vector3(sx * 1.19, y, zc), Vector3(0.10, 0.14, hz * 2.0), cc, true)
			for e in [-1.0, 1.0]:
				b.box(Vector3(sx * 1.17, y0 + h * 0.5, zc + e * (hz - 0.07)), Vector3(0.15, h, 0.14), cc, true)
				b.box(Vector3(sx * 1.15, y0 - 0.02, zc + e * (hz - 0.10)), Vector3(0.18, 0.14, 0.18), Kit.c(Kit.STEEL, STEEL * 0.7), true)
			if c.q > 0:
				Txt.put(b, String(p[1]) if k == 0 else String(pal[(idx * 5 + 4) % pal.size()][1]), Vector3(sx * 1.222, y0 + 1.5, zc), Vector3(0, 0, -sx), 0.62 if hz > 4.0 else 0.42, Kit.c(Kit.PAINT, Color(0.90, 0.88, 0.82)))
				Txt.put(b, "%s U %d" % [String(p[1]).substr(0, 3), 410000 + c.num * 37], Vector3(sx * 1.222, y0 + 2.25, zc - sx * (hz - 1.3)), Vector3(0, 0, -sx), 0.14, Kit.c(Kit.PAINT, Color(0.90, 0.88, 0.82)))
		for e in [-1.0, 1.0]:                                   # the ends: one with doors, lock rods and handles
			b.quad(Vector3(-1.2, y0, zc + e * (hz - 0.05)), Vector3(1.2, y0, zc + e * (hz - 0.05)), Vector3(1.2, y0 + h, zc + e * (hz - 0.05)), Vector3(-1.2, y0 + h, zc + e * (hz - 0.05)), Vector3(0, 0, e), cc)
			for x in [-0.75, -0.3, 0.3, 0.75]:
				b.box(Vector3(x, y0 + h * 0.5, zc + e * hz), Vector3(0.05, h - 0.2, 0.05), Kit.c(Kit.STEEL, STEEL), true)
				if c.q > 0:
					b.box(Vector3(x + 0.12, y0 + 1.1, zc + e * (hz + 0.02)), Vector3(0.28, 0.05, 0.04), Kit.c(Kit.STEEL, STEEL), true)
		b.uv = Vector2.ZERO
