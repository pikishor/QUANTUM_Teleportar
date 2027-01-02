class_name TowerDress
extends RefCounted
## w150-rooms (owner: "going in a building I still see just a box"): how a walk-in tower floor LOOKS. TowerFloors decides the plan and the colliders (its box list);
## this draws each box as the thing it is (Kenney furniture models, bevelled panelled joinery, cushions), and adds the building's own architecture (skirting, cornices,
## pilasters, ceiling beams, angled corners, columns, lamp fittings), soft contact shadows and the clutter of people who use the place. All of it goes into the tower's
## one mesh. `tf` is the TowerFloors; frame (u, v, y).

const MB := preload("res://scripts/world/mesh_builder.gd")

## surface classes of shaders/tower_floors.gdshader
const PAINT := 0.0
const WALL := 2.0
const WOODC := 6.0
const SOFT := 7.0
const METALC := 8.0
const TILE := 9.0
const CARPET := 10.0
const MARBLE := 11.0
const PLY := 12.0

static var enabled := OS.get_environment("W150R_OLD") != "1"
const SOFT_PIECES := ["sofa", "armchair", "chair_cushion", "bed_double", "bed_single"]


# --- shapes ---------------------------------------------------------------------------------------------------------------

## A box with chamfered edges: light rolls round it, so a counter or a cushion does not read as a cube.
static func bbox(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, col: Color, cls := PAINT, bev := 0.035) -> void:
	tf._cls = cls
	var b := minf(bev, minf(minf(u1 - u0, v1 - v0), y1 - y0) * 0.45)
	var big := maxf(u1 - u0, maxf(v1 - v0, y1 - y0))
	if b < 0.004 or (tf._tier == 0 and (b < 0.045 or big < 0.4)) or (tf._tier == 1 and (b < 0.02 or big < 0.25)):          # (a bevel nobody can see costs 32 triangles)
		tf._mbox(u0, v0, y0, u1, v1, y1, col)
		return
	# (w150 checker: the 44 triangles come from a table made once: a floor of rooms has thousands of these boxes)
	if _tab.is_empty():
		_make_table()
	var t: Vector3 = tf._cur["t"]
	var n: Vector3 = tf._cur["n"]
	var o := tf.at(tf._cur, 0.0, 0.0, 0.0)
	var pu := [t * u0, t * (u0 + b), t * (u1 - b), t * u1]
	var pv := [n * v0, n * (v0 + b), n * (v1 - b), n * v1]
	var py := [y0, y0 + b, y1 - b, y1]
	var pts := PackedVector3Array()
	pts.resize(24)
	for c in 8:
		for ax in 3:
			var iu := (3 if c & 1 else 0) if ax == 0 else (2 if c & 1 else 1)
			var iy := (3 if c & 2 else 0) if ax == 1 else (2 if c & 2 else 1)
			var iv := (3 if c & 4 else 0) if ax == 2 else (2 if c & 4 else 1)
			var q: Vector3 = o + pu[iu] + pv[iv]
			q.y += py[iy]
			pts[c * 3 + ax] = q
	var flip := t.cross(n).y > 0.0
	var count := _tab.size()
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var us := PackedVector2Array()
	vs.resize(count * 3)
	ns.resize(count * 3)
	cs.resize(count * 3)
	us.resize(count * 3)
	us.fill(Vector2(cls, tf._cy))
	var alpha := 1.0 if col.a > TowerFloors.GLOW_A * 0.6 else 0.0
	var i := 0
	for tri: Array in _tab:
		var nl: Vector3 = tri[3]
		var nw := t * nl.x + n * nl.z
		nw.y += nl.y
		var k: float = tri[4]
		var cc := Color(col.r * k, col.g * k, col.b * k, alpha)
		vs[i] = pts[tri[0]]
		vs[i + 1] = pts[tri[2] if flip else tri[1]]
		vs[i + 2] = pts[tri[1] if flip else tri[2]]
		for j in 3:
			ns[i + j] = nw
			cs[i + j] = cc
		i += 3
	tf._v.append_array(vs)
	tf._nm.append_array(ns)
	tf._c.append_array(cs)
	tf._uv.append_array(us)


static var _tab: Array = []          ## bevelled box: [corner * 3 + axis (three of them), normal (u, y, v), shade]


## The triangles of a bevelled box: six faces, twelve edges, eight corners. A corner (bits: +u 1, +y 2, +v 4) has one vertex on each of its three faces.
static func _make_table() -> void:
	var tab: Array = []
	var where := func(id: int) -> Vector3:
		var c := id / 3
		var ax := id % 3
		var s := Vector3(1.0 if c & 1 else -1.0, 1.0 if c & 2 else -1.0, 1.0 if c & 4 else -1.0)
		var p := s * 0.7
		p[ax] = s[ax]
		return p
	var add := func(ids: Array, shade: float) -> void:
		var a: Vector3 = where.call(ids[0])
		var nn: Vector3 = ((where.call(ids[1]) as Vector3) - a).cross((where.call(ids[2]) as Vector3) - a).normalized()
		var mid := Vector3.ZERO
		for id: int in ids:
			mid += where.call(id)
		if nn.dot(mid) < 0.0:
			nn = -nn
		for i in range(1, ids.size() - 1):
			var b: int = ids[i]
			var c: int = ids[i + 1]
			if ((where.call(b) as Vector3) - a).cross((where.call(c) as Vector3) - a).dot(nn) > 0.0:       # Godot: clockwise is the front (u, y, v is right-handed when t x n points down)
				var q := b
				b = c
				c = q
			tab.append([ids[0], b, c, nn, shade])
	var bits := [1, 2, 4]
	for axis in 3:
		var b1: int = bits[(axis + 1) % 3]
		var b2: int = bits[(axis + 2) % 3]
		var bx: int = bits[axis]
		for s in 2:
			var ids := []
			for pr: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				ids.append((s * bx + int(pr[0]) * b1 + int(pr[1]) * b2) * 3 + axis)
			add.call(ids, 1.0 if axis == 1 and s == 1 else (0.7 if axis == 1 else (0.86 if axis == 0 else 0.93)))
		for s1 in 2:
			for s2 in 2:
				var c0: int = s1 * b1 + s2 * b2
				var c1: int = c0 + bx
				var up := ((c0 & 2) != 0) or axis == 1
				add.call([c0 * 3 + (axis + 1) % 3, c1 * 3 + (axis + 1) % 3, c1 * 3 + (axis + 2) % 3, c0 * 3 + (axis + 2) % 3], 1.05 if up else 0.72)
	for c in 8:
		add.call([c * 3, c * 3 + 1, c * 3 + 2], 1.02 if c & 2 else 0.72)
	_tab = tab


## A convex face, wound to look away from `centre`.
static func _poly(tf: TowerFloors, pts: Array, centre: Vector3, col: Color) -> void:
	var mid := Vector3()
	for p: Vector3 in pts:
		mid += p
	mid /= pts.size()
	var nn: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).cross((pts[2] as Vector3) - (pts[0] as Vector3)).normalized()
	if nn.dot(mid - centre) < 0.0:
		nn = -nn
		pts.reverse()
	col.a = 1.0 if col.a > TowerFloors.GLOW_A * 0.6 else 0.0
	for i in range(1, pts.size() - 1):
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		if (b - a).cross(c - a).dot(nn) > 0.0:       # Godot: clockwise is the front
			var t := b
			b = c
			c = t
		tf._v.append(a)
		tf._v.append(b)
		tf._v.append(c)
		for j in 3:
			tf._nm.append(nn)
			tf._c.append(col)
			tf._uv.append(Vector2(tf._cls, tf._cy))


## An upright prism of `n` sides (a column, a barrel, a cup, a lamp shade), radius r0 at the foot and r1 at the head.
static func cyl(tf: TowerFloors, u: float, v: float, y0: float, y1: float, r0: float, r1: float, col: Color, cls := PAINT, n := 10, cap := true) -> void:
	tf._cls = cls
	var centre := tf.at(tf._cur, u, v, (y0 + y1) * 0.5)
	var top := []
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		_poly(tf, [tf.at(tf._cur, u + cos(a) * r0, v + sin(a) * r0, y0), tf.at(tf._cur, u + cos(b) * r0, v + sin(b) * r0, y0),
			tf.at(tf._cur, u + cos(b) * r1, v + sin(b) * r1, y1), tf.at(tf._cur, u + cos(a) * r1, v + sin(a) * r1, y1)], centre, col)
		top.append(tf.at(tf._cur, u + cos(a) * r1, v + sin(a) * r1, y1))
	if cap:
		_poly(tf, top, centre, col * 1.06)


## A furniture model fitted into (u0..u1, v0..v1, y..y+h), its front toward `face` (a direction in (u, v)). False when the model is missing.
static func model(tf: TowerFloors, piece: String, u0: float, v0: float, y: float, u1: float, v1: float, h: float, face: Vector2, col := Color(0.5, 0.42, 0.34)) -> bool:
	var t: Vector3 = tf._cur["t"]
	var n: Vector3 = tf._cur["n"]
	var d := t * face.x + n * face.y
	var yaw := atan2(-d.x, -d.z)
	var du := u1 - u0
	var dv := v1 - v0
	var fit := Vector3(du, h, dv) if absf(t.x) > 0.7 else Vector3(dv, h, du)
	var sb := MB.new()
	var centre := tf.at(tf._cur, (u0 + u1) * 0.5, (v0 + v1) * 0.5, y)
	if not InteriorFurniture.append_piece(sb, piece, centre, fit, yaw, col, col, Color(0.45, 0.33, 0.24), 0.0):
		return false
	var tone := wood_tone(tf._cur["kind"])
	for i in sb.idx:
		var c: Color = sb.cols[i]
		var cls := WOODC
		var glow := c.a > 0.9
		var id: float = sb.uvs[i].x
		var out := Color(minf(c.r * 1.55, 1.0), minf(c.g * 1.55, 1.0), minf(c.b * 1.55, 1.0), 1.0 if glow else 0.0)
		if id == InteriorFurniture.C_METAL:
			cls = METALC
		elif id == InteriorFurniture.C_SOFT:
			cls = SOFT if piece in SOFT_PIECES or c.r <= c.b * 1.2 else WOODC
		if cls == WOODC and not glow:
			var l := out.r * 0.3 + out.g * 0.55 + out.b * 0.15
			out = Color(lerpf(l, out.r, 0.45) * tone.r, lerpf(l, out.g, 0.45) * tone.g, lerpf(l, out.b, 0.45) * tone.b, 0.0)       # the building's own timber, not orange pine
		tf._v.append(sb.verts[i])
		tf._nm.append(sb.norms[i])
		tf._c.append(out)
		tf._uv.append(Vector2(cls, tf._cy))
	return true


static func wood_tone(kind: StringName) -> Color:
	match kind:
		&"hotel": return Color(0.3, 0.21, 0.16)
		&"office": return Color(0.5, 0.47, 0.44)
		&"warehouse": return Color(0.55, 0.47, 0.38)
	return Color(0.62, 0.5, 0.4)


## A soft shadow on the floor under a thing: dark in the middle, fading out (the tower's second, multiplying surface).
static func shadow(tf: TowerFloors, u0: float, v0: float, u1: float, v1: float, y: float, k := 0.5) -> void:
	var g := 0.28
	var yy := y + 0.022
	var inner := [Vector2(u0 + 0.08, v0 + 0.08), Vector2(u1 - 0.08, v0 + 0.08), Vector2(u1 - 0.08, v1 - 0.08), Vector2(u0 + 0.08, v1 - 0.08)]
	var outer := [Vector2(u0 - g, v0 - g), Vector2(u1 + g, v0 - g), Vector2(u1 + g, v1 + g), Vector2(u0 - g, v1 + g)]
	var dark := Color(1.0 - k, 1.0 - k, 1.0 - k)
	var add := func(p: Vector2, c: Color) -> void:
		tf._sh_v.append(tf.at(tf._cur, p.x, p.y, yy))
		tf._sh_c.append(c)
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		for i: int in tri:
			add.call(inner[i], dark)
	for i in 4:
		var j := (i + 1) % 4
		for p: Array in [[inner[i], dark], [outer[i], Color.WHITE], [outer[j], Color.WHITE], [inner[i], dark], [outer[j], Color.WHITE], [inner[j], dark]]:
			add.call(p[0], p[1])


# --- the box list ----------------------------------------------------------------------------------------------------------

## Draws floor boxes: [u0, v0, y0, u1, v1, y1, solid, colour, glow, tag]. `full`: the hero's own floor (models and clutter); the floors above and below get plain joinery.
static func furniture(tf: TowerFloors, boxes: Array, floor_y: float, full: bool) -> void:
	var lot: CityLayout.Lot = tf._cur["lot"]
	var idx := 0
	for b: Array in boxes:
		idx += 1
		var u0: float = b[0]
		var v0: float = b[1]
		var y0: float = b[2]
		var u1: float = b[3]
		var v1: float = b[4]
		var y1: float = b[5]
		var tag: StringName = b[9]
		var col: Color = b[7]
		var glow: bool = b[8]
		var h := y1 - y0
		var on_floor := absf(y0 - floor_y) < 0.03
		var seed_k := lot.index * 131 + idx * 7 + int(floor_y * 3.0)
		var broken: bool = tf.is_broken(floor_y, idx)
		if on_floor and bool(b[6]) and tag != &"wall" and tag != &"corner":
			shadow(tf, u0, v0, u1, v1, floor_y)
		if glow:
			col.a = TowerFloors.GLOW_A
		var face := Vector2(0, -1)
		if b.size() > 11:
			face = b[11]
			if b[10] != "" and not (broken and tag == &"table"):
				if (full and model(tf, b[10], u0, v0, y0, u1, v1, h, face, col)):
					if tag == &"table" or tag == &"desk":
						_clutter(tf, u0, v0, y1, u1, v1, seed_k, broken)
					elif tag == &"shelf":
						_books(tf, u0, v0, y0, u1, v1, y1, seed_k)
					continue
				if not full:
					bbox(tf, u0, v0, y0, u1, v1, y1, col, WOODC)
					continue
		if _plan_piece(tf, b, floor_y, face, full, broken, seed_k):
			continue
		match tag:
			&"wall":
				tf._cls = WALL
				tf._mbox(u0, v0, y0, u1, v1, y1, col)
				_wall_trim(tf, b, floor_y)
				if absf(y0 - (floor_y + TowerFloors.DOOR_H - 0.6)) < 0.03 and u1 - u0 < 1.3:
					_frame(tf, u0, u1, (v0 + v1) * 0.5, floor_y, y0)
			&"tilewall":
				tf._cls = TILE
				tf._mbox(u0, v0, y0, u1, v1, y1, col)
			&"door":
				pass                                             # the wall piece over it draws the frame
			&"chair":
				if on_floor:
					var back_plus := _back_plus(boxes, b)
					face = Vector2(0, -1) if back_plus else Vector2(0, 1)
					if not (full and model(tf, "chair_cushion", u0, v0, y0, u1, v1, 0.95, face, Color(0.35, 0.45, 0.6))):
						bbox(tf, u0, v0, y0 + 0.4, u1, v1, y0 + 0.48, col, SOFT)
						_legs(tf, u0, v0, y0, u1, v1, y0 + 0.4, col)
			&"sofa":
				if on_floor:
					var tall := minf(0.95, y1 - y0 + 0.45)
					if not (full and model(tf, "sofa", u0, v0, y0, u1, v1, tall, face, col * 1.4)):
						_cushions(tf, u0, v0, y0, u1, v1, col)
			&"armchair":
				if not (full and model(tf, "armchair", u0, v0, y0, u1, v1, 0.95, face, col * 1.3)):
					_cushions(tf, u0, v0, y0, u1, v1, col)
			&"bed":
				if on_floor:
					if full:
						var piece := "bed_double" if u1 - u0 > 1.4 else "bed_single"
						if model(tf, piece, u0, v0, y0, u1, v1, 0.85, face, col):
							continue
					_cushions(tf, u0, v0, y0, u1, v1, col)
			&"plant":
				if on_floor:
					if broken:
						_shards(tf, (u0 + u1) * 0.5, (v0 + v1) * 0.5, floor_y, TowerFloors.POT, seed_k)
					elif not (full and model(tf, "plant", u0 - 0.1, v0 - 0.1, y0, u1 + 0.1, v1 + 0.1, 1.35, face)):
						cyl(tf, (u0 + u1) * 0.5, (v0 + v1) * 0.5, y0, y0 + 0.45, 0.18, 0.25, col, PAINT, 8)
						cyl(tf, (u0 + u1) * 0.5, (v0 + v1) * 0.5, y0 + 0.45, y0 + 1.25, 0.32, 0.05, TowerFloors.PLANT, SOFT, 7)
			&"table":
				var low := h < 0.5
				if not (full and model(tf, "table_coffee" if low else "table", u0, v0, y0, u1, v1, h, face)):
					bbox(tf, u0, v0, y1 - 0.07, u1, v1, y1, col, WOODC)
					_legs(tf, u0, v0, y0, u1, v1, y1 - 0.07, col)
				if full:
					_clutter(tf, u0, v0, y1, u1, v1, seed_k, broken)
			&"desk":
				if on_floor and h > 0.9:                               # the reception counter: panelled front, a top that overhangs
					_counter(tf, u0, v0, y0, u1, v1, y1, col)
				elif on_floor:
					if not (full and model(tf, "desk", u0, v0, y0, u1, v1, 0.75, face)):
						bbox(tf, u0, v0, y1 - 0.06, u1, v1, y1, col, WOODC)
						_legs(tf, u0, v0, y0, u1, v1, y1 - 0.06, col)
					if full:
						_clutter(tf, u0, v0, y1, u1, v1, seed_k, false)
				else:
					bbox(tf, u0, v0, y0, u1, v1, y1, col, WOODC, 0.02)
			&"counter":
				if on_floor:
					_counter(tf, u0, v0, y0, u1, v1, y1, col)
				else:
					bbox(tf, u0, v0, y0, u1, v1, y1, col, MARBLE, 0.015)
			&"screen", &"tv", &"till":
				if glow:
					_screen(tf, u0, v0, y0, u1, v1, y1, col, broken)
				elif on_floor and tag == &"tv":
					if not (full and model(tf, "tv_cabinet", u0, v0, y0, u1, v1, h, Vector2(0, 1))):
						bbox(tf, u0, v0, y0, u1, v1, y1, col, WOODC)
				else:
					bbox(tf, u0, v0, y0, u1, v1, y1, col, METALC, 0.012)
			&"wardrobe", &"mail":
				_cabinet(tf, u0, v0, y0, u1, v1, y1, col, tag == &"mail")
			&"nightstand":
				if not (full and model(tf, "side_table", u0, v0, y0, u1, v1, h, face)):
					bbox(tf, u0, v0, y0, u1, v1, y1, col, WOODC)
				if full and not broken:
					cyl(tf, (u0 + u1) * 0.5, (v0 + v1) * 0.5, y1, y1 + 0.22, 0.03, 0.02, TowerFloors.METAL, METALC, 6)
					cyl(tf, (u0 + u1) * 0.5, (v0 + v1) * 0.5, y1 + 0.2, y1 + 0.44, 0.16, 0.09, Color(1.0, 0.82, 0.5, TowerFloors.GLOW_A), PAINT, 8)
			&"fridge":
				if not (full and model(tf, "fridge", u0, v0, y0, u1, v1, h, Vector2(1, 0))):
					bbox(tf, u0, v0, y0, u1, v1, y1, col, METALC, 0.06)
			&"kitchen":
				if on_floor:
					_kitchen(tf, u0, v0, y0, u1, v1, y1, full, face.x if b.size() > 11 else 1.0)
				else:
					bbox(tf, u0, v0, y0, u1, v1, y1, col, MARBLE, 0.01)
			&"bench":
				bbox(tf, u0, v0, y1 - 0.14, u1, v1, y1, col, SOFT, 0.06)
				_legs(tf, u0, v0, y0, u1, v1, y1 - 0.14, TowerFloors.METAL)
			&"crate":
				if not (full and model(tf, "box_closed", u0, v0, y0, u1, v1, h, face)):
					bbox(tf, u0, v0, y0, u1, v1, y1, col, PLY)
			&"barrel":
				cyl(tf, (u0 + u1) * 0.5, (v0 + v1) * 0.5, y0, y1, (u1 - u0) * 0.46, (u1 - u0) * 0.46, col, METALC, 12)
				for k in 3:
					cyl(tf, (u0 + u1) * 0.5, (v0 + v1) * 0.5, y0 + h * (0.12 + 0.34 * k), y0 + h * (0.17 + 0.34 * k), (u1 - u0) * 0.49, (u1 - u0) * 0.49, col * 0.7, METALC, 12, false)
			&"column":
				var cu := (u0 + u1) * 0.5
				var cv := (v0 + v1) * 0.5
				var r := (u1 - u0) * 0.42
				bbox(tf, u0, v0, y0, u1, v1, y0 + 0.22, col * 0.8, MARBLE, 0.05)
				cyl(tf, cu, cv, y0 + 0.22, y1 - 0.3, r, r * 0.88, col, MARBLE, 12, false)
				bbox(tf, u0, v0, y1 - 0.3, u1, v1, y1 - 0.1, col * 0.9, MARBLE, 0.07)
				bbox(tf, u0 - 0.08, v0 - 0.08, y1 - 0.1, u1 + 0.08, v1 + 0.08, y1, col, MARBLE, 0.02)
				shadow(tf, u0, v0, u1, v1, floor_y)
			&"toilet":
				var cu2 := (u0 + u1) * 0.5
				bbox(tf, u0, v0, y0, u1, v0 + 0.2, y0 + 0.85, Color(0.92, 0.93, 0.95), PAINT, 0.04)
				cyl(tf, cu2, v0 + 0.42, y0, y0 + 0.4, 0.13, 0.22, Color(0.92, 0.93, 0.95), PAINT, 10)
				cyl(tf, cu2, v0 + 0.42, y0 + 0.4, y0 + 0.45, 0.23, 0.23, Color(0.85, 0.86, 0.9), PAINT, 10)
			&"sink":
				if not model(tf, "sink", u0, v0, y0, u1, v1, 0.95, Vector2(0, 1)):
					bbox(tf, u0, v0, y0 + 0.75, u1, v1, y0 + 0.9, Color(0.92, 0.93, 0.95), PAINT, 0.05)
				bbox(tf, u0 + 0.05, v0 - 0.02, y0 + 1.15, u1 - 0.05, v0 + 0.03, y0 + 1.95, Color(0.55, 0.68, 0.75), METALC, 0.01)
			&"shelf" when u1 - u0 < 0.1:                                 # an upright: two steel posts and a brace, not a slab
				for vv in [v0, v1 - 0.06]:
					bbox(tf, u0, vv, y0, u1, vv + 0.06, y1, col * 0.8, METALC, 0.008)
				bbox(tf, u0 + 0.01, v0, y1 - 0.05, u1 - 0.01, v1, y1, col * 0.8, METALC, 0.008)
			_:
				var cls := PAINT
				if tag == &"shelf":
					cls = METALC if h > 0.9 or h < 0.1 else PLY
				bbox(tf, u0, v0, y0, u1, v1, y1, col, cls, 0.018)
	tf._cls = PAINT


## The pieces TowerRooms lays out. True when drawn here.
static func _plan_piece(tf: TowerFloors, b: Array, floor_y: float, face: Vector2, full: bool, broken: bool, seed_k: int) -> bool:
	var u0: float = b[0]
	var v0: float = b[1]
	var y0: float = b[2]
	var u1: float = b[3]
	var v1: float = b[4]
	var y1: float = b[5]
	var col: Color = b[7]
	var um := (u0 + u1) * 0.5
	var vm := (v0 + v1) * 0.5
	var along_u := u1 - u0 > v1 - v0
	match b[9] as StringName:
		&"floor_wood", &"floor_carpet", &"floor_tile", &"rug", &"runner":
			tf._cls = {&"floor_wood": 13.0, &"floor_carpet": CARPET, &"floor_tile": 14.0, &"rug": CARPET, &"runner": CARPET}[b[9]]
			tf._mbox(u0, v0, y0, u1, v1, y1, col, 32)
			if b[9] == &"runner" and full:                                       # a pale line along both edges
				for e: Array in ([[u0, v0 + 0.1, u1, v0 + 0.16], [u0, v1 - 0.16, u1, v1 - 0.1]] if along_u else [[u0 + 0.1, v0, u0 + 0.16, v1], [u1 - 0.16, v0, u1 - 0.1, v1]]):
					tf._mbox(e[0], e[1], y0, e[2], e[3], y1 + 0.003, Color(0.5, 0.4, 0.2), 32)
		&"paper":
			tf._cls = WALL
			tf._mbox(u0, v0, y0, u1, v1, y1, col, 15)
			if full and tf._tier > 0 and not along_u and y0 < floor_y + 0.5:                     # the lower wall is panelled
				var v := v0 + 0.25
				while v + 0.9 < v1:
					for e: Array in [[v, v + 0.9, y0 + 0.1, y0 + 0.13], [v, v + 0.9, y1 - 0.13, y1 - 0.1], [v, v + 0.03, y0 + 0.1, y1 - 0.1], [v + 0.87, v + 0.9, y0 + 0.1, y1 - 0.1]]:
						tf._mbox(u0 - 0.014, e[0], e[2], u1 + 0.014, e[1], e[3], col * 1.3, 63)
					v += 1.05
		&"glazing":
			var n := maxi(1, int((u1 - u0) / 1.3))
			var w := (u1 - u0) / n
			for i in n:
				tf._pane(false, vm, Rect2(u0 + w * i, y0, w, y1 - y0), y0, y1)
			bbox(tf, u0, v0 - 0.03, y0, u1, v1 + 0.03, y0 + 0.05, col, METALC, 0.01)
		&"lamp":
			cyl(tf, um, vm, y0, y0 + 0.04, 0.15, 0.15, TowerFloors.METAL * 0.5, METALC, 12)
			cyl(tf, um, vm, y0 + 0.04, y1 - 0.3, 0.018, 0.018, TowerFloors.METAL * 0.6, METALC, 6, false)
			cyl(tf, um, vm, y1 - 0.34, y1, 0.22, 0.14, Color(col.r, col.g, col.b, TowerFloors.GLOW_A), PAINT, 12)
		&"pendant":
			cyl(tf, um, vm, y0 + 0.3, y1, 0.012, 0.012, Color(0.04, 0.04, 0.04), METALC, 5, false)
			cyl(tf, um, vm, y0 + 0.05, y0 + 0.32, 0.22, 0.05, Color(0.1, 0.09, 0.08), METALC, 12)
			cyl(tf, um, vm, y0, y0 + 0.06, 0.15, 0.2, Color(col.r, col.g, col.b, TowerFloors.GLOW_A), PAINT, 12)
		&"art":
			var g := 0.05
			bbox(tf, u0, v0, y0, u1, v1, y1, Color(0.1, 0.07, 0.04), WOODC, 0.012)
			tf._cls = PAINT
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_k
			for side in [u0 - 0.006, u1 + 0.006]:
				tf._mbox(side - 0.002, v0 + g, y0 + g, side + 0.002, v1 - g, y1 - g, Color(0.6, 0.57, 0.5), 3)
				for i in 5:
					var a := rng.randf_range(v0 + g, v1 - g - 0.2)
					var c := rng.randf_range(y0 + g, y1 - g - 0.2)
					var o: float = (0.003 + 0.001 * i) * (1.0 if side > um else -1.0)
					tf._mbox(side + o - 0.001, a, c, side + o + 0.001, minf(a + rng.randf_range(0.15, 0.7), v1 - g), minf(c + rng.randf_range(0.1, 0.45), y1 - g), col.lerp(Color(rng.randf(), rng.randf(), rng.randf()) * 0.5, 0.4), 3)
		&"art_u":
			bbox(tf, u0, v0, y0, u1, v1, y1, Color(0.1, 0.07, 0.04), WOODC, 0.012)
			tf._cls = PAINT
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_k
			tf._mbox(u0 + 0.05, v1 + 0.002, y0 + 0.05, u1 - 0.05, v1 + 0.004, y1 - 0.05, Color(0.6, 0.57, 0.5), 8)
			for i in 6:
				var a := rng.randf_range(u0 + 0.06, u1 - 0.5)
				var c := rng.randf_range(y0 + 0.06, y1 - 0.3)
				tf._mbox(a, v1 + 0.004 + 0.001 * i, c, minf(a + rng.randf_range(0.2, 0.8), u1 - 0.06), v1 + 0.005 + 0.001 * i, minf(c + rng.randf_range(0.1, 0.5), y1 - 0.06), col.lerp(Color(rng.randf(), rng.randf(), rng.randf()) * 0.5, 0.4), 8)
		&"stone":
			tf._cls = MARBLE
			tf._mbox(u0, v0, y0, u1, v1, y1, col, 32)
		&"plinth":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, WOODC, 0.03)
		&"pad":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, SOFT, 0.07)
		&"mirror":
			bbox(tf, u0 - 0.004, v0 - 0.03, y0 - 0.03, u1 - 0.004, v1 + 0.03, y1 + 0.03, Color(0.2, 0.2, 0.2), METALC, 0.004)
			tf._cls = METALC
			tf._mbox(u0, v0, y0, u1 + 0.002, v1, y1, col, 3)
		&"tub":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, PAINT, 0.12)
			tf._cls = PAINT
			bbox(tf, u0 + 0.12, v0 + 0.12, y1 - 0.02, u1 - 0.12, v1 - 0.12, y1 + 0.004, Color(0.18, 0.34, 0.4), METALC, 0.002)
			cyl(tf, um, v0 + 0.08, y1, y1 + 0.22, 0.02, 0.02, Color(0.6, 0.6, 0.6), METALC, 6)
		&"washer":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, PAINT, 0.03)
			_disc(tf, u1 + 0.004 if face.x > 0.0 else u0 - 0.004, vm, (y0 + y1) * 0.5 - 0.04, 0.22, 0.02 * face.x, Color(0.4, 0.42, 0.44))
			_disc(tf, u1 + 0.026 if face.x > 0.0 else u0 - 0.026, vm, (y0 + y1) * 0.5 - 0.04, 0.17, 0.004 * face.x, Color(0.04, 0.07, 0.1))
			tf._cls = PAINT
			tf._mbox(u0 - 0.006, v0 + 0.06, y1 - 0.13, u1 + 0.006, v0 + 0.2, y1 - 0.07, Color(0.3, 0.9, 0.5, TowerFloors.GLOW_A), 3)
		&"vending":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, METALC, 0.03)
			tf._cls = PAINT
			var fu := absf(face.x) > 0.5
			for r in 4:
				for c in 4:
					var can: Color = [Color(0.7, 0.1, 0.08), Color(0.1, 0.4, 0.7), Color(0.75, 0.6, 0.1), Color(0.15, 0.55, 0.25)][(r * 3 + c * 5 + seed_k) % 4]
					can.a = TowerFloors.GLOW_A
					var yy := y0 + 0.62 + 0.28 * r
					if fu:
						var d := (v1 - v0 - 0.3) / 4.0
						var at_u := u1 + 0.004 if face.x > 0.0 else u0 - 0.004
						tf._mbox(at_u - 0.003, v0 + 0.1 + d * c, yy, at_u + 0.003, v0 + 0.05 + d * (c + 1), yy + 0.2, can, 3)
					else:
						var d := (u1 - u0 - 0.3) / 4.0
						var at_v := v1 + 0.004 if face.y > 0.0 else v0 - 0.004
						tf._mbox(u0 + 0.1 + d * c, at_v - 0.003, yy, u0 + 0.05 + d * (c + 1), at_v + 0.003, yy + 0.2, can, 12)
		&"rack_it":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, METALC, 0.02)
			tf._cls = PAINT
			for r in 9:
				var yy := y0 + 0.16 + 0.21 * r
				tf._mbox(u0 - 0.006, v0 + 0.06, yy, u1 + 0.006, v1 - 0.06, yy + 0.16, Color(0.07, 0.075, 0.08), 3)
				for i in 3:
					var on := (seed_k * 7 + r * 5 + i * 3) % 4
					if on > 0:
						tf._mbox(u0 - 0.01, v0 + 0.1 + 0.09 * i, yy + 0.06, u1 + 0.01, v0 + 0.15 + 0.09 * i, yy + 0.1, Color(0.2, 1.0, 0.5, TowerFloors.GLOW_A) if on < 3 else Color(0.2, 0.6, 1.0, TowerFloors.GLOW_A), 3)
		&"copier":
			bbox(tf, u0, v0, y0, u1, v1, y1 - 0.18, col, PAINT, 0.03)
			bbox(tf, u0 + 0.05, v0 + 0.05, y1 - 0.18, u1 - 0.1, v1 - 0.05, y1, Color(0.1, 0.1, 0.11), PAINT, 0.03)
			tf._cls = PAINT
			tf._mbox(u0 - 0.01, v0 + 0.1, y1 - 0.3, u1 + 0.01, v0 + 0.4, y1 - 0.2, Color(0.3, 0.8, 1.0, TowerFloors.GLOW_A), 3)
		&"lockers":
			_cabinet(tf, u0, v0, y0, u1, v1, y1, col, true)
		&"bottles":
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_k
			var v := v0
			while v < v1 - 0.06:
				if rng.randf() < 0.86:
					var c: Color = [Color(0.1, 0.32, 0.12), Color(0.35, 0.14, 0.03), Color(0.5, 0.5, 0.46), Color(0.1, 0.2, 0.4), Color(0.45, 0.06, 0.06)][rng.randi() % 5]
					var h := rng.randf_range(0.17, 0.26)
					cyl(tf, um, v + 0.05, y0, y0 + h, 0.04, 0.04, c, METALC, 6, false)
					cyl(tf, um, v + 0.05, y0 + h, y0 + h + 0.07, 0.04, 0.014, c, METALC, 6)
				v += 0.13 if tf._tier > 0 else 0.2
		&"backlight":
			tf._cls = PAINT
			col.a = TowerFloors.GLOW_A
			tf._mbox(u0, v0, y0, u1, v1, y1, Color(col.r * 0.45, col.g * 0.45, col.b * 0.45, TowerFloors.GLOW_A), 3)
		&"toolboard":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, PLY, 0.005)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_k
			var v := v0 + 0.15
			while v < v1 - 0.25:
				var h := rng.randf_range(0.18, 0.5)
				bbox(tf, u0 - 0.03, v, y1 - 0.12 - h, u1 + 0.03, v + 0.05, y1 - 0.12, [Color(0.4, 0.42, 0.44), Color(0.5, 0.08, 0.05), Color(0.1, 0.1, 0.1)][rng.randi() % 3], METALC, 0.008)
				bbox(tf, u0 - 0.03, v - 0.05, y1 - 0.2, u1 + 0.03, v + 0.1, y1 - 0.12, Color(0.4, 0.42, 0.44), METALC, 0.008)
				v += 0.27
		&"goods":                                                              # shelves full of packets, both faces
			var len := (u1 - u0) if along_u else (v1 - v0)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_k
			bbox(tf, u0, v0, y0, u1, v1, y0 + 0.14, col * 0.6, METALC, 0.01)
			bbox(tf, u0 if along_u else um - 0.02, vm - 0.02 if along_u else v0, y0 + 0.14, u1 if along_u else um + 0.02, vm + 0.02 if along_u else v1, y1, col, METALC, 0.004)
			for e in [0.0, len - 0.05]:
				bbox(tf, u0 + e if along_u else u0, v0 if along_u else v0 + e, y0, u0 + e + 0.05 if along_u else u1, v1 if along_u else v0 + e + 0.05, y1, col * 0.8, METALC, 0.008)
			var rows := maxi(2, int((y1 - y0 - 0.1) / 0.42))
			for r in rows:
				var yy := y0 + 0.14 + (y1 - y0 - 0.14) * r / rows
				bbox(tf, u0, v0, yy, u1, v1, yy + 0.025, col, METALC, 0.006)
				var s := 0.08
				while s < len - 0.2:
					var c: Color = [Color(0.55, 0.05, 0.03), Color(0.03, 0.18, 0.42), Color(0.6, 0.38, 0.02), Color(0.06, 0.3, 0.09), Color(0.55, 0.52, 0.45), Color(0.3, 0.06, 0.3)][rng.randi() % 6]
					var run := rng.randi_range(2, 4)
					var w := rng.randf_range(0.09, 0.17) * (1.0 if tf._tier > 0 else 1.5)
					var h := rng.randf_range(0.16, 0.3)
					tf._cls = PAINT
					for q in run:
						if s > len - 0.2 or not full:
							break
						if rng.randf() < 0.9:
							var two := tf._tier > 0
							if along_u:
								tf._mbox(u0 + s, v0 + 0.03, yy + 0.025, u0 + s + w, v1 - 0.03, yy + 0.025 + h, c, 44 if two else 12)
							else:
								tf._mbox(u0 + 0.03, v0 + s, yy + 0.025, u1 - 0.03, v0 + s + w, yy + 0.025 + h, c, 35 if two else 3)
							for side in (2 if two else 0):
								var d0 := 0.04 if side == 0 else 0.0
								if along_u:
									tf._mbox(u0 + s + 0.015, v0 + 0.028 if side == 0 else vm, yy + 0.06 + d0, u0 + s + w - 0.015, vm if side == 0 else v1 - 0.028, yy + 0.06 + h * 0.3, Color(0.7, 0.68, 0.6), 4 if side == 0 else 8)
								else:
									tf._mbox(u0 + 0.028 if side == 0 else um, v0 + s + 0.015, yy + 0.06, um if side == 0 else u1 - 0.028, v0 + s + w - 0.015, yy + 0.06 + h * 0.3, Color(0.7, 0.68, 0.6), 1 if side == 0 else 2)
						s += w + 0.012
					if not full:
						s += 0.5
					s += 0.03
		&"cooler":                                                              # a run of glass-doored fridges full of bottles, facing -u
			if b[8]:
				return true                                                      # (the old lit slab: the fridge draws its own light)
			bbox(tf, u0 + 0.3, v0, y0, u1, v1, y1, Color(0.2, 0.22, 0.24), METALC, 0.03)
			bbox(tf, u0, v0, y0, u1, v1, y0 + 0.16, Color(0.1, 0.11, 0.12), METALC, 0.01)
			bbox(tf, u0, v0, y1 - 0.2, u1, v1, y1, Color(0.06, 0.16, 0.3), METALC, 0.02)
			tf._cls = PAINT
			tf._mbox(u0 - 0.004, v0 + 0.05, y1 - 0.16, u0, v1 - 0.05, y1 - 0.05, Color(0.5, 0.85, 1.0, TowerFloors.GLOW_A), 1)
			tf._mbox(u0 + 0.29, v0 + 0.03, y0 + 0.2, u0 + 0.3, v1 - 0.03, y1 - 0.22, Color(0.3, 0.42, 0.48, TowerFloors.GLOW_A), 1)
			var n := maxi(1, int((v1 - v0) / 0.75))
			var w := (v1 - v0) / n
			for i in n + 1:
				bbox(tf, u0, v0 + w * i - 0.025 if i > 0 else v0, y0 + 0.16, u0 + 0.05, v0 + w * i + 0.025 if i < n else v1, y1 - 0.2, Color(0.5, 0.52, 0.54), METALC, 0.006)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_k
			for r in 4:
				var yy := y0 + 0.2 + 0.39 * r
				bbox(tf, u0 + 0.06, v0, yy, u0 + 0.3, v1, yy + 0.02, Color(0.5, 0.52, 0.54), METALC, 0.004)
				var v := v0 + 0.08
				var c := Color()
				while v < v1 - 0.1 and full:
					if rng.randf() < 0.25 or c == Color():
						c = [Color(0.5, 0.04, 0.03), Color(0.04, 0.3, 0.1), Color(0.5, 0.3, 0.02), Color(0.04, 0.14, 0.45), Color(0.5, 0.5, 0.5)][rng.randi() % 5]
					tf._cls = PAINT
					tf._mbox(u0 + 0.1, v, yy + 0.02, u0 + 0.18, v + 0.08, yy + 0.25, c, 45)
					tf._mbox(u0 + 0.12, v + 0.02, yy + 0.25, u0 + 0.16, v + 0.06, yy + 0.31, c * 0.7, 13)
					v += 0.115 if tf._tier > 0 else 0.2
			for i in n:
				tf._pane(true, u0, Rect2(v0 + w * i, y0 + 0.16, w, y1 - y0 - 0.36), y0 + 0.16, y1 - 0.2, false)
				bbox(tf, u0 - 0.04, v0 + w * (i + 1) - 0.09, y0 + 0.75, u0 - 0.015, v0 + w * (i + 1) - 0.06, y0 + 1.25, Color(0.6, 0.62, 0.64), METALC, 0.004)
		&"fruit":
			for i in 12:
				var fu2 := lerpf(u0, u1, (float(i % 4) + 0.5) / 4.0)
				var fv2 := lerpf(v0, v1, (float(i / 4) + 0.5) / 3.0)
				bbox(tf, fu2 - 0.05, fv2 - 0.05, y0, fu2 + 0.05, fv2 + 0.05, y0 + 0.1, col * (0.8 + 0.1 * (i % 4)), PAINT, 0.03)
		&"board":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, PAINT, 0.01)
			tf._cls = PAINT
			for side in [v0 - 0.006, v1 + 0.006]:
				for i in 6:
					var w := (u1 - u0 - 0.3) / 6.0
					tf._mbox(u0 + 0.15 + w * i, side - 0.002, y0 + 0.13, u0 + 0.15 + w * (i + 0.66), side + 0.002, y0 + 0.13 + [0.2, 0.14, 0.2, 0.2, 0.14, 0.2][i], Color(0.95, 0.93, 0.85, TowerFloors.GLOW_A), 12)
			for u in [u0 + 0.2, u1 - 0.2]:
				cyl(tf, u, vm, y1, y1 + 0.9, 0.01, 0.01, TowerFloors.METAL, METALC, 4, false)
		&"line":
			tf._cls = PAINT
			tf._mbox(u0, v0, y0, u1, v1, y1, col, 32)
		&"glazing_v":
			var n := maxi(1, int((v1 - v0) / 1.3))
			var w := (v1 - v0) / n
			for i in n:
				tf._pane(true, um, Rect2(v0 + w * i, y0, w, y1 - y0), y0, y1)
		&"hiball":
			cyl(tf, um, vm, y0 + 0.3, y1, 0.02, 0.02, TowerFloors.METAL * 0.5, METALC, 6, false)
			cyl(tf, um, vm, y0 + 0.04, y0 + 0.34, 0.34, 0.1, TowerFloors.METAL * 0.7, METALC, 14)
			cyl(tf, um, vm, y0, y0 + 0.05, 0.28, 0.3, Color(col.r, col.g, col.b, TowerFloors.GLOW_A), PAINT, 14)
		&"pallet":
			for i in 3:
				bbox(tf, u0, v0 + (v1 - v0 - 0.1) * i / 2.0, y0, u1, v0 + (v1 - v0 - 0.1) * i / 2.0 + 0.1, y0 + 0.1, TowerFloors.WOOD, PLY, 0.005)
			bbox(tf, u0, v0, y0 + 0.1, u1, v1, y0 + 0.14, TowerFloors.WOOD, PLY, 0.005)
			var nr := maxi(1, int((y1 - y0 - 0.14) / 0.38))
			var hh := (y1 - y0 - 0.14) / nr
			for r in nr:
				for i in 4:
					var bu := u0 + 0.05 + (u1 - u0 - 0.1) * 0.5 * (i % 2)
					var bv := v0 + 0.05 + (v1 - v0 - 0.1) * 0.5 * (i / 2)
					var at_y := y0 + 0.14 + hh * r
					bbox(tf, bu + 0.01, bv + 0.01, at_y, bu + (u1 - u0 - 0.1) * 0.5 - 0.01, bv + (v1 - v0 - 0.1) * 0.5 - 0.01, at_y + hh - 0.01, col * (0.9 + 0.15 * ((i + r) % 3)), PLY, 0.012)
					tf._cls = PAINT
					tf._mbox(bu + 0.005, bv + 0.2, at_y + hh * 0.4, bu + (u1 - u0 - 0.1) * 0.5 - 0.005, bv + 0.3, at_y + hh - 0.006, Color(0.5, 0.44, 0.3), 35)
		&"forklift":
			var c2 := col
			bbox(tf, u0 + 0.75, v0 + 0.1, y0 + 0.25, u1 - 0.1, v1 - 0.1, y0 + 0.75, c2, METALC, 0.06)
			bbox(tf, u1 - 0.55, v0 + 0.1, y0 + 0.3, u1, v1 - 0.1, y0 + 1.05, Color(0.06, 0.06, 0.06), METALC, 0.1)
			bbox(tf, u0 + 1.15, v0 + 0.32, y0 + 0.75, u0 + 1.65, v1 - 0.32, y0 + 0.92, Color(0.05, 0.05, 0.05), SOFT, 0.05)
			bbox(tf, u0 + 1.6, v0 + 0.32, y0 + 0.85, u0 + 1.72, v1 - 0.32, y0 + 1.4, Color(0.05, 0.05, 0.05), SOFT, 0.05)
			for q: Vector2 in [Vector2(u0 + 0.8, v0 + 0.14), Vector2(u0 + 0.8, v1 - 0.2), Vector2(u1 - 0.5, v0 + 0.14), Vector2(u1 - 0.5, v1 - 0.2)]:
				bbox(tf, q.x, q.y, y0 + 0.7, q.x + 0.06, q.y + 0.06, y1, Color(0.06, 0.06, 0.06), METALC, 0.008)
			bbox(tf, u0 + 0.76, v0 + 0.1, y1 - 0.06, u1 - 0.4, v1 - 0.1, y1, Color(0.06, 0.06, 0.06), METALC, 0.02)
			for vv in [v0 + 0.3, v1 - 0.38]:                                       # the mast and the forks
				bbox(tf, u0 + 0.6, vv, y0 + 0.05, u0 + 0.7, vv + 0.08, y1, TowerFloors.METAL * 0.5, METALC, 0.01)
				bbox(tf, u0 - 0.35, vv, y0 + 0.08, u0 + 0.62, vv + 0.1, y0 + 0.13, TowerFloors.METAL, METALC, 0.01)
			bbox(tf, u0 + 0.56, v0 + 0.2, y0 + 0.13, u0 + 0.62, v1 - 0.2, y0 + 0.8, TowerFloors.METAL * 0.6, METALC, 0.01)
			for wu in [u0 + 0.95, u1 - 0.4]:
				for wv in [v0 + 0.02, v1 - 0.2]:
					var centre := tf.at(tf._cur, wu, wv + 0.09, y0 + 0.25)
					var f0 := []
					var f1 := []
					for i in 12:
						var an := TAU * i / 12.0
						f0.append(tf.at(tf._cur, wu + cos(an) * 0.25, wv, y0 + 0.25 + sin(an) * 0.25))
						f1.append(tf.at(tf._cur, wu + cos(an) * 0.25, wv + 0.18, y0 + 0.25 + sin(an) * 0.25))
					tf._cls = PAINT
					for i in 12:
						_poly(tf, [f0[i], f0[(i + 1) % 12], f1[(i + 1) % 12], f1[i]], centre, Color(0.03, 0.03, 0.03))
					_poly(tf, f0, centre, Color(0.08, 0.08, 0.08))
					_poly(tf, f1, centre, Color(0.08, 0.08, 0.08))
		&"toy", &"post":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, METALC if b[9] == &"post" else PAINT, 0.02 if b[9] == &"toy" else 0.006)
		&"trim":
			bbox(tf, u0, v0, y0, u1, v1, y1, col, WOODC, 0.03)
		&"panel":                                                              # a padded headboard
			var n := maxi(2, int((v1 - v0) / 0.45))
			var w := (v1 - v0) / n
			for i in n:
				bbox(tf, u0 - 0.02, v0 + w * i + 0.01, y0 + 0.3, u1 + 0.05, v0 + w * (i + 1) - 0.01, y1, col * 1.6, SOFT, 0.03)
		&"slats":
			var n := int((u1 - u0) / 0.14)
			var w := (u1 - u0) / n
			for i in n:
				bbox(tf, u0 + w * i + 0.02, v0, y0, u0 + w * (i + 1) - 0.02, v1, y1, col, WOODC, 0.012)
		&"logo":
			tf._cls = PAINT
			var c := Color(col.r, col.g, col.b, TowerFloors.GLOW_A)
			var name_w := u1 - u0
			for i in 7:                                                          # a monogram and a bar: the building's own sign
				var hh: float = (y1 - y0) * [0.5, 1.0, 0.75, 1.0, 0.6, 0.85, 0.5][(i + seed_k) % 7]
				tf._mbox(u0 + name_w * i / 7.0 + 0.02, v0, y0, u0 + name_w * (i + 0.62) / 7.0, v1, y0 + hh, c, 63)
			tf._mbox(u0 - 0.1, v0, y0 - 0.12, u1 + 0.1, v1, y0 - 0.06, c, 63)
		&"stage":
			tf._cls = 13.0
			tf._mbox(u0, v0, y0, u1, v1, y1, col * 2.0, 32)
			tf._cls = WOODC
			tf._mbox(u0, v0, y0, u1, v1, y1, col, 15)
		&"steps":
			bbox(tf, u0, v0, y0, u0 + (u1 - u0) * 0.5, v1, y0 + (y1 - y0) * 0.66, col * 1.5, WOODC, 0.02)
			bbox(tf, u0, v0, y0, u1, v1, y0 + (y1 - y0) * 0.33, col * 1.5, WOODC, 0.02)
			tf._cls = PAINT
			tf._mbox(u1 - 0.03, v0, y0 + 0.02, u1 + 0.004, v1, y0 + 0.05, Color(1.0, 0.75, 0.4, TowerFloors.GLOW_A), 2)
		&"rail":
			bbox(tf, u0, v0, y1 - 0.05, u1, v1, y1, Color(0.3, 0.2, 0.1), WOODC, 0.015)
			var u := u0 + 0.1
			while u < u1:
				bbox(tf, u, v0 + 0.01, y0, u + 0.025, v1 - 0.01, y1 - 0.05, col, METALC, 0.004)
				u += 0.24
		_:
			return false
	return true


## A flat round plate facing along u (a washing machine's door).
static func _disc(tf: TowerFloors, u: float, v: float, y: float, r: float, d: float, col: Color) -> void:
	tf._cls = METALC
	var pts := []
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(tf.at(tf._cur, u + d, v + cos(a) * r, y + sin(a) * r))
	_poly(tf, pts, tf.at(tf._cur, u - signf(d) * 0.2, v, y), col)


static func _back_plus(boxes: Array, seat: Array) -> bool:
	for b: Array in boxes:
		if b[9] == &"chair" and absf(float(b[0]) - float(seat[0])) < 0.01 and float(b[2]) > float(seat[2]) + 0.3 and absf(float(b[1]) - float(seat[1])) < 0.6:
			return float(b[1]) > float(seat[1]) + 0.2
	return true


static func _legs(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, col: Color) -> void:
	for u in [u0 + 0.04, u1 - 0.1]:
		for v in [v0 + 0.04, v1 - 0.1]:
			tf._cls = METALC
			tf._mbox(u, v, y0, u + 0.06, v + 0.06, y1, col * 0.6, 15)


static func _cushions(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, col: Color) -> void:
	bbox(tf, u0, v0, y0 + 0.08, u1, v1, y0 + 0.3, col * 0.8, SOFT, 0.06)
	var n := maxi(1, int((u1 - u0) / 0.75))
	var w := (u1 - u0) / n
	for i in n:
		bbox(tf, u0 + w * i + 0.02, v0 + 0.02, y0 + 0.3, u0 + w * (i + 1) - 0.02, v1 - 0.18, y0 + 0.5, col, SOFT, 0.09)
		bbox(tf, u0 + w * i + 0.02, v1 - 0.24, y0 + 0.4, u0 + w * (i + 1) - 0.02, v1, y0 + 0.92, col * 1.1, SOFT, 0.1)


static func _counter(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, col: Color) -> void:
	bbox(tf, u0 + 0.04, v0 + 0.04, y0, u1 - 0.04, v1 - 0.04, y0 + 0.1, col * 0.4, METALC, 0.01)
	bbox(tf, u0, v0, y0 + 0.1, u1, v1, y1 - 0.06, col, WOODC, 0.04)
	bbox(tf, u0 - 0.07, v0 - 0.07, y1 - 0.06, u1 + 0.07, v1 + 0.07, y1, Color(0.82, 0.8, 0.76), MARBLE, 0.02)
	var along_u := u1 - u0 > v1 - v0
	var len := (u1 - u0) if along_u else (v1 - v0)
	var n := maxi(1, int(len / 0.7))
	var w := len / n
	for i in n:
		for side in 2:
			if along_u:
				var vv := v0 - 0.022 if side == 0 else v1 + 0.002
				bbox(tf, u0 + w * i + 0.08, vv, y0 + 0.22, u0 + w * (i + 1) - 0.08, vv + 0.02, y1 - 0.18, col * 1.25, WOODC, 0.008)
			else:
				var uu := u0 - 0.022 if side == 0 else u1 + 0.002
				bbox(tf, uu, v0 + w * i + 0.08, y0 + 0.22, uu + 0.02, v0 + w * (i + 1) - 0.08, y1 - 0.18, col * 1.25, WOODC, 0.008)


static func _cabinet(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, col: Color, slots: bool) -> void:
	bbox(tf, u0, v0, y0, u1, v1, y1, col, METALC if slots else WOODC, 0.03)
	if y1 - y0 < 0.6:
		return
	var along_u := u1 - u0 >= v1 - v0
	var len := (u1 - u0) if along_u else (v1 - v0)
	var n := maxi(1, int(len / (0.35 if slots else 0.55)))
	var rows := 3 if slots else 1
	var w := len / n
	var hh := (y1 - y0 - 0.1) / rows
	for i in n:
		for r in rows:
			var yy := y0 + 0.05 + hh * r
			for side in 2:
				var d: float = -0.016 if side == 0 else 0.002
				if along_u:
					var vv := (v0 if side == 0 else v1) + d
					bbox(tf, u0 + w * i + 0.03, vv, yy + 0.03, u0 + w * (i + 1) - 0.03, vv + 0.014, yy + hh - 0.03, col * 1.18, METALC if slots else WOODC, 0.005)
					tf._cls = METALC
					tf._mbox(u0 + w * (i + 1) - 0.11, vv - 0.008, yy + hh * 0.5 - 0.06, u0 + w * (i + 1) - 0.08, vv + 0.022, yy + hh * 0.5 + 0.06, Color(0.8, 0.7, 0.4))
				else:
					var uu := (u0 if side == 0 else u1) + d
					bbox(tf, uu, v0 + w * i + 0.03, yy + 0.03, uu + 0.014, v0 + w * (i + 1) - 0.03, yy + hh - 0.03, col * 1.18, WOODC, 0.005)


static func _kitchen(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, full: bool, side := 1.0) -> void:
	var n := maxi(1, int((v1 - v0) / 0.65))
	var w := (v1 - v0) / n
	var ok := full
	var f := Vector2(side, 0)
	for i in n:
		ok = ok and model(tf, "kitchen_sink" if i == 1 else "kitchen_cabinet", u0, v0 + w * i, y0, u1, v0 + w * (i + 1), 0.92, f)
	if not ok:
		bbox(tf, u0, v0, y0, u1, v1, y1, Color(0.85, 0.84, 0.8), WOODC)
	if full:
		var a := u0 if side > 0.0 else u1 - 0.38
		for i in n:
			model(tf, "kitchen_upper", a, v0 + w * i, y0 + 1.5, a + 0.38, v0 + w * (i + 1), 0.7, f)
		model(tf, "microwave", u0 + 0.1, v0 + 0.05, y1 + 0.04, u0 + 0.5, v0 + 0.55, 0.3, f)
		model(tf, "coffee_machine", u0 + 0.12, v1 - 0.4, y1 + 0.04, u0 + 0.42, v1 - 0.12, 0.34, f)


static func _screen(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, col: Color, broken: bool) -> void:
	var along_u := u1 - u0 >= v1 - v0
	bbox(tf, u0 - 0.02, v0 - 0.01, y0 - 0.02, u1 + 0.02, v1 + 0.01, y1 + 0.02, Color(0.06, 0.06, 0.07), METALC, 0.012)
	var dark := Color(0.03, 0.04, 0.05)
	tf._cls = PAINT
	tf._cls = PAINT if broken else 15.0
	# bars of a picture on both faces (a shot screen stays black with a crack)
	var rows := 5
	var hh := (y1 - y0) / rows
	for side in 2:
		for r in rows:
			var k := fposmod(sin(float(r) * 7.3 + u0 * 3.1 + v0) * 91.7, 1.0)
			var c := dark if broken else Color(col.r * (0.25 + 0.5 * k), col.g * (0.25 + 0.5 * k), col.b * (0.3 + 0.5 * k), TowerFloors.GLOW_A)
			var s0 := 0.02
			var s1 := (u1 - u0 if along_u else v1 - v0) * (0.45 + 0.52 * k) if not broken else (u1 - u0 if along_u else v1 - v0) - 0.02
			if along_u:
				var vv := v0 - 0.016 if side == 0 else v1 + 0.016
				tf._mbox(u0 + s0, vv - 0.002, y0 + hh * r + 0.008, u0 + s1, vv + 0.002, y0 + hh * (r + 1) - 0.008, c, 4 if side == 0 else 8)
			else:
				var uu := u0 - 0.028 if side == 0 else u1 + 0.028
				tf._mbox(uu - 0.002, v0 + s0, y0 + hh * r + 0.008, uu + 0.002, v0 + s1, y0 + hh * (r + 1) - 0.008, c, 1 if side == 0 else 2)
	tf._cls = PAINT
	if broken:
		for i in 4:
			bbox(tf, lerpf(u0, u1, 0.2 + i * 0.18), v0 - 0.022, lerpf(y0, y1, 0.3 + 0.15 * (i % 2)), lerpf(u0, u1, 0.3 + i * 0.18), v1 + 0.022, lerpf(y0, y1, 0.32 + 0.15 * (i % 2)), Color(0.6, 0.7, 0.75), METALC, 0.003)


## What people leave on a table: papers, a cup, a bottle, a book stack. Broken: glass on the top.
static func _clutter(tf: TowerFloors, u0: float, v0: float, y: float, u1: float, v1: float, seed_k: int, broken: bool) -> void:
	if u1 - u0 < 0.5 or v1 - v0 < 0.4:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_k
	var n := clampi(int((u1 - u0) * (v1 - v0) * 3.0), 2, 6)
	for i in n:
		var u := rng.randf_range(u0 + 0.12, u1 - 0.12)
		var v := rng.randf_range(v0 + 0.12, v1 - 0.12)
		match rng.randi() % 4:
			0:
				bbox(tf, u - 0.11, v - 0.08, y, u + 0.11, v + 0.08, y + 0.008, Color(0.86, 0.85, 0.8), PAINT, 0.002)
			1:
				cyl(tf, u, v, y, y + 0.1, 0.035, 0.042, [Color(0.75, 0.2, 0.15), Color(0.9, 0.9, 0.86), Color(0.15, 0.35, 0.6)][rng.randi() % 3], PAINT, 8)
			2:
				if broken:
					_shards(tf, u, v, y, Color(0.2, 0.5, 0.3), seed_k + i)
				else:
					cyl(tf, u, v, y, y + 0.18, 0.045, 0.045, Color(0.12, 0.38, 0.2), METALC, 8, false)
					cyl(tf, u, v, y + 0.18, y + 0.29, 0.045, 0.016, Color(0.12, 0.38, 0.2), METALC, 8)
			_:
				for k in 3:
					bbox(tf, u - 0.12 + 0.01 * k, v - 0.08, y + 0.035 * k, u + 0.12, v + 0.08, y + 0.035 * k + 0.032, [Color(0.5, 0.12, 0.1), Color(0.12, 0.22, 0.4), Color(0.55, 0.45, 0.15)][k], PAINT, 0.004)


## Books on a bookcase that stands against a wall along v: rows of spines with gaps, a few lying flat.
static func _books(tf: TowerFloors, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, seed_k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_k
	tf._cls = PAINT
	var wide := 1.0 if tf._tier > 0 else 2.2
	for r in 4:
		var yy := y0 + (y1 - y0) * (0.09 + 0.225 * r)
		var v := v0 + 0.07
		while v < v1 - 0.12:
			if rng.randf() < 0.16:
				v += rng.randf_range(0.08, 0.22)
				continue
			var w := rng.randf_range(0.03, 0.06) * wide
			var c: Color = [Color(0.28, 0.05, 0.04), Color(0.05, 0.12, 0.25), Color(0.07, 0.17, 0.1), Color(0.35, 0.28, 0.14), Color(0.4, 0.38, 0.33), Color(0.16, 0.08, 0.16)][rng.randi() % 6]
			tf._mbox(u0 + 0.1, v, yy, u1 - 0.06, v + w - 0.004, yy + rng.randf_range(0.2, 0.31), c, 35)
			v += w


static func _shards(tf: TowerFloors, u: float, v: float, y: float, col: Color, seed_k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_k
	for i in 9:
		var a := u + rng.randf_range(-0.3, 0.3)
		var b := v + rng.randf_range(-0.3, 0.3)
		bbox(tf, a - 0.04, b - 0.025, y, a + 0.04, b + 0.03, y + rng.randf_range(0.01, 0.05), col * rng.randf_range(0.7, 1.3), METALC, 0.006)


## Skirting and cornice on both faces of an inner wall piece.
static func _wall_trim(tf: TowerFloors, b: Array, floor_y: float) -> void:
	var along_u := float(b[3]) - float(b[0]) >= float(b[4]) - float(b[1])
	var out := 0.03
	var trim := Color(0.13, 0.085, 0.055)
	if along_u and absf(float(b[2]) - floor_y) < 0.03 and float(b[3]) - float(b[0]) > 1.4:
		_wall_things(tf, float(b[0]), float(b[3]), float(b[1]), floor_y, int(float(b[0]) * 7.0 + floor_y * 3.0))
	var ys: Array = []
	if absf(float(b[2]) - floor_y) < 0.03:
		ys.append([floor_y, floor_y + 0.16, trim])
		ys.append([floor_y + 1.02, floor_y + 1.07, trim])
	ys.append([float(b[5]) - 0.14, float(b[5]), Color(0.85, 0.83, 0.78)])
	for y: Array in ys:
		if along_u:
			bbox(tf, b[0], float(b[1]) - out, y[0], b[3], float(b[4]) + out, y[1], y[2], WOODC, 0.015)
		else:
			bbox(tf, float(b[0]) - out, b[1], y[0], float(b[3]) + out, b[4], y[1], y[2], WOODC, 0.015)


## What hangs on and stands against a long inner wall (its -v face, toward the open floor): a picture with a picture lamp, a notice board, an extinguisher, a radiator.
static func _wall_things(tf: TowerFloors, u0: float, u1: float, v: float, y: float, k: int) -> void:
	if absi(k) % 5 == 4:
		return
	var um := (u0 + u1) * 0.5
	var art: Color = [Color(0.7, 0.24, 0.18), Color(0.16, 0.38, 0.58), Color(0.72, 0.55, 0.16), Color(0.22, 0.46, 0.3)][absi(k) % 4]
	if absi(k) % 3 == 2:
		bbox(tf, um - 0.55, v - 0.05, y + 1.25, um + 0.55, v, y + 2.15, Color(0.24, 0.16, 0.09), PLY, 0.012)
		for i in 6:
			tf._cls = PAINT
			var pu := um - 0.46 + 0.31 * (i % 3)
			var py := y + 1.34 + 0.38 * (i / 3)
			tf._mbox(pu, v - 0.058, py, pu + 0.22, v - 0.05, py + 0.28, Color(0.9, 0.9, 0.84) if i != 4 else art, 4)
	else:
		bbox(tf, um - 0.55, v - 0.06, y + 1.3, um + 0.55, v, y + 2.15, Color(0.14, 0.1, 0.07), WOODC, 0.018)
		tf._cls = PAINT
		tf._mbox(um - 0.46, v - 0.066, y + 1.39, um + 0.46, v - 0.06, y + 2.06, art, 4)
		tf._mbox(um - 0.3, v - 0.07, y + 1.39, um - 0.02, v - 0.066, y + 1.75, art * 0.45, 4)
		tf._mbox(um + 0.05, v - 0.07, y + 1.68, um + 0.3, v - 0.066, y + 1.92, Color(0.9, 0.82, 0.6), 4)
		bbox(tf, um - 0.2, v - 0.14, y + 2.25, um + 0.2, v - 0.02, y + 2.31, Color(1.0, 0.86, 0.6, TowerFloors.GLOW_A), PAINT, 0.015)
	# radiator under it, an extinguisher by the end
	if absi(k) % 2 == 1:
		return
	for i in 9:
		bbox(tf, um - 0.5 + i * 0.115, v - 0.12, y + 0.24, um - 0.42 + i * 0.115, v - 0.03, y + 0.82, Color(0.82, 0.82, 0.8), METALC, 0.025)
	cyl(tf, u0 + 0.22, v - 0.12, y + 0.35, y + 0.85, 0.09, 0.09, Color(0.75, 0.08, 0.06), METALC, 8)
	cyl(tf, u0 + 0.22, v - 0.12, y + 0.85, y + 0.93, 0.03, 0.03, Color(0.12, 0.12, 0.12), METALC, 6)


## The frame of a doorway u0..u1 in a wall at v.
static func _frame(tf: TowerFloors, u0: float, u1: float, v: float, y: float, top: float) -> void:
	var kind: StringName = tf._cur["kind"]
	var c := Color(0.12, 0.07, 0.04) if kind == &"hotel" else (Color(0.2, 0.22, 0.24) if kind == &"office" or kind == &"warehouse" else Color(0.5, 0.48, 0.43))
	bbox(tf, u0 - 0.08, v - 0.11, y, u0 + 0.01, v + 0.11, top + 0.05, c, PAINT, 0.02)
	bbox(tf, u1 - 0.01, v - 0.11, y, u1 + 0.08, v + 0.11, top + 0.05, c, PAINT, 0.02)
	bbox(tf, u0 - 0.1, v - 0.12, top, u1 + 0.1, v + 0.12, top + 0.1, c, PAINT, 0.02)


# --- the building's architecture --------------------------------------------------------------------------------------------

## Skirting, cornice, pilasters between the windows, beams across the ceiling, lamp fittings and pictures on the walls of floor y0..y1.
static func shell(tf: TowerFloors, y0: float, y1: float, iu: float, iv: float, du: float, street: bool, kind: StringName, full: bool) -> void:
	var trim := Color(0.13, 0.085, 0.055) if kind != &"warehouse" else Color(0.5, 0.38, 0.05)
	var light := Color(0.86, 0.84, 0.79)
	var su := TowerFloors.SHAFT_L + TowerFloors.SW_T
	var sv := TowerFloors.SHAFT_W + TowerFloors.SW_T
	# [along u?, at, from, to, inward]
	var runs: Array = [[true, 0.0, su, iu, 1.0], [false, 0.0, sv, iv, 1.0], [false, iu, 0.0, iv, -1.0]]
	if street:
		runs.append([true, iv, 0.0, du - TowerFloors.DOOR_W * 0.5 - 0.15, -1.0])
		runs.append([true, iv, du + TowerFloors.DOOR_W * 0.5 + 0.15, iu, -1.0])
	else:
		runs.append([true, iv, 0.0, iu, -1.0])
	for r: Array in runs:
		if float(r[3]) - float(r[2]) < 0.3:
			continue
		var a: float = r[1]
		var k: float = r[4]
		for band: Array in [[y0, y0 + 0.17, 0.035, trim], [y1 - 0.18, y1 - 0.09, 0.05, light], [y1 - 0.09, y1, 0.11, light]]:
			var d: float = band[2]
			if r[0]:
				bbox(tf, r[2], minf(a, a + d * k), band[0], r[3], maxf(a, a + d * k), band[1], band[3], WOODC, 0.015)
			else:
				bbox(tf, minf(a, a + d * k), r[2], band[0], maxf(a, a + d * k), r[3], band[1], band[3], WOODC, 0.015)
		if not full:
			continue
		var s := float(r[2]) + 3.0
		while s < float(r[3]) - 1.0:
			var p0 := a
			var p1 := a + 0.14 * k
			if r[0]:
				bbox(tf, s - 0.2, minf(p0, p1), y0 + 0.17, s + 0.2, maxf(p0, p1), y1 - 0.18, light * 0.92, WALL, 0.04)
				bbox(tf, s - 0.27, minf(p0, p1), y1 - 0.4, s + 0.27, maxf(p0, a + 0.19 * k), y1 - 0.18, light, WOODC, 0.04)
			else:
				bbox(tf, minf(p0, p1), s - 0.2, y0 + 0.17, maxf(p0, p1), s + 0.2, y1 - 0.18, light * 0.92, WALL, 0.04)
				bbox(tf, minf(p0, a + 0.19 * k), s - 0.27, y1 - 0.4, maxf(p0, a + 0.19 * k), s + 0.27, y1 - 0.18, light, WOODC, 0.04)
			s += 6.0
	if not full:
		return
	# beams between the lamp rows, and a fitting round each lamp panel
	var bu := 5.5
	while bu < iu - 0.5:
		var v_from := sv if bu < su + TowerFloors.LIFT_BAY.size.x else 0.0
		bbox(tf, bu - 0.14, v_from, y1 - 0.26, bu + 0.14, iv, y1, Color(0.16, 0.1, 0.06) if kind == &"hotel" else (Color(0.2, 0.21, 0.22) if kind == &"warehouse" else light * 0.75), WOODC, 0.04)
		bu += 5.0
	var gu := 3.0
	while gu < iu - 1.0:
		var gv := TowerFloors.SHAFT_W + 2.0
		while gv < iv - 1.0:
			for e: Array in [[-0.68, -0.38, 0.68, -0.3], [-0.68, 0.3, 0.68, 0.38], [-0.68, -0.3, -0.6, 0.3], [0.6, -0.3, 0.68, 0.3]]:
				tf._cls = METALC
				tf._mbox(gu + e[0], gv + e[1], y1 - 0.08, gu + e[2], gv + e[3], y1, Color(0.35, 0.36, 0.38))
			gv += 5.0
		gu += 5.0
	# framed pictures on the side walls between the windows' sill line and the cornice
	var pv := sv + 1.5
	var i := 0
	while pv < iv - 1.5:
		var col: Color = [Color(0.65, 0.25, 0.2), Color(0.18, 0.4, 0.55), Color(0.7, 0.55, 0.18), Color(0.25, 0.45, 0.28)][i % 4]
		bbox(tf, 0.14, pv - 0.4, y0 + 1.5, 0.19, pv + 0.4, y0 + 2.1, Color(0.16, 0.11, 0.07), WOODC, 0.012)
		tf._cls = PAINT
		tf._mbox(0.19, pv - 0.32, y0 + 1.57, 0.197, pv + 0.32, y0 + 2.03, col, 2)
		tf._mbox(0.197, pv - 0.2, y0 + 1.57, 0.2, pv + 0.05, y0 + 1.82, col * 0.5, 2)
		pv += 6.0
		i += 1
